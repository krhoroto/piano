import Foundation

public enum MIDIOrigin: String, Codable { case hardware, demo, test }

public enum MIDIEventType: String, Codable { case noteOn, noteOff, controlChange, other }

/// Raw-ish MIDI event as stored (spec §5, §7 MIDIEvent).
public struct MIDIEventRecord: Codable, Hashable {
    public var sourceID: Int32
    public var monotonicNs: UInt64
    public var channel: UInt8
    public var type: MIDIEventType
    public var pitch: UInt8?
    public var velocity: UInt8?
    public var controller: UInt8?
    public var value: UInt8?
    public var origin: MIDIOrigin

    public init(sourceID: Int32 = 0, monotonicNs: UInt64, channel: UInt8 = 0, type: MIDIEventType, pitch: UInt8? = nil,
                velocity: UInt8? = nil, controller: UInt8? = nil, value: UInt8? = nil, origin: MIDIOrigin = .hardware) {
        self.sourceID = sourceID; self.monotonicNs = monotonicNs; self.channel = channel; self.type = type
        self.pitch = pitch; self.velocity = velocity; self.controller = controller; self.value = value; self.origin = origin
    }

    public var seconds: Double { Double(monotonicNs) / 1e9 }
    public static func noteOn(_ p: Int, _ v: Int = 64, at s: Double, origin: MIDIOrigin = .test) -> MIDIEventRecord {
        MIDIEventRecord(monotonicNs: UInt64(s * 1e9), type: .noteOn, pitch: UInt8(p), velocity: UInt8(v), origin: origin)
    }
    public static func noteOff(_ p: Int, at s: Double, origin: MIDIOrigin = .test) -> MIDIEventRecord {
        MIDIEventRecord(monotonicNs: UInt64(s * 1e9), type: .noteOff, pitch: UInt8(p), velocity: 0, origin: origin)
    }
    public static func cc(_ c: Int, _ v: Int, at s: Double, origin: MIDIOrigin = .test) -> MIDIEventRecord {
        MIDIEventRecord(monotonicNs: UInt64(s * 1e9), type: .controlChange, controller: UInt8(c), value: UInt8(v), origin: origin)
    }
}

/// MIDI 1.0 byte-stream parser. Handles running status, real-time bytes interleaved
/// anywhere, SysEx skipping, and packets split mid-message (state persists across calls).
/// Note On with velocity 0 is normalized to Note Off.
public struct MIDI1StreamParser {
    private var status: UInt8 = 0
    private var data: [UInt8] = []
    private var inSysEx = false
    public let sourceID: Int32
    public let origin: MIDIOrigin

    public init(sourceID: Int32 = 0, origin: MIDIOrigin = .hardware) { self.sourceID = sourceID; self.origin = origin }

    public mutating func reset() { status = 0; data = []; inSysEx = false }

    public mutating func feed(_ bytes: [UInt8], timestampNs: UInt64) -> [MIDIEventRecord] {
        var out: [MIDIEventRecord] = []
        for b in bytes {
            if b >= 0xF8 { continue }                     // real-time: clock, active sensing, etc.
            if b == 0xF0 { inSysEx = true; continue }
            if b == 0xF7 { inSysEx = false; continue }
            if inSysEx { if b & 0x80 != 0 { inSysEx = false } else { continue } }
            if b & 0x80 != 0 {
                if b >= 0xF0 { status = 0; data = []; continue } // system common: drop, cancels running status
                status = b; data = []; continue
            }
            guard status != 0 else { continue }
            data.append(b)
            let kind = status & 0xF0
            let need = (kind == 0xC0 || kind == 0xD0) ? 1 : 2
            if data.count == need {
                let ch = status & 0x0F
                switch kind {
                case 0x90:
                    let t: MIDIEventType = data[1] == 0 ? .noteOff : .noteOn
                    out.append(MIDIEventRecord(sourceID: sourceID, monotonicNs: timestampNs, channel: ch, type: t,
                                               pitch: data[0], velocity: data[1], origin: origin))
                case 0x80:
                    out.append(MIDIEventRecord(sourceID: sourceID, monotonicNs: timestampNs, channel: ch, type: .noteOff,
                                               pitch: data[0], velocity: data[1], origin: origin))
                case 0xB0:
                    out.append(MIDIEventRecord(sourceID: sourceID, monotonicNs: timestampNs, channel: ch, type: .controlChange,
                                               controller: data[0], value: data[1], origin: origin))
                default: break
                }
                data = []  // keep status for running status
            }
        }
        return out
    }

    /// Convert a MIDI 1.0 channel-voice UMP word (message type 0x2) to bytes.
    public static func bytes(fromUMP word: UInt32) -> [UInt8]? {
        guard (word >> 28) & 0xF == 0x2 else { return nil }
        let st = UInt8((word >> 16) & 0xFF), d1 = UInt8((word >> 8) & 0x7F), d2 = UInt8(word & 0x7F)
        let kind = st & 0xF0
        return (kind == 0xC0 || kind == 0xD0) ? [st, d1] : [st, d1, d2]
    }
}

/// Physical key state + sustain pedal → separates key release from sounding end (spec §5).
public struct KeyStateTracker {
    public struct Sounding: Hashable { public let pitch: Int; public let onNs: UInt64; public var releaseNs: UInt64?; public var soundingEndNs: UInt64? }
    private(set) public var held: [Int: UInt64] = [:]      // pitch → on time
    private(set) public var sustained: Set<Int> = []
    private(set) public var pedal: [UInt8: UInt8] = [64: 0, 66: 0, 67: 0]
    private(set) public var completed: [Sounding] = []
    private var open: [Int: Sounding] = [:]

    public init() {}

    public var sustainDown: Bool { (pedal[64] ?? 0) >= 64 }
    public var stuckKeys: [Int] { held.keys.sorted() }

    public mutating func apply(_ e: MIDIEventRecord) {
        switch e.type {
        case .noteOn:
            let p = Int(e.pitch!)
            if var prev = open[p] {        // overlapping note-on on same key: close previous
                prev.releaseNs = prev.releaseNs ?? e.monotonicNs; prev.soundingEndNs = e.monotonicNs
                completed.append(prev)
            }
            held[p] = e.monotonicNs; sustained.remove(p)
            open[p] = Sounding(pitch: p, onNs: e.monotonicNs, releaseNs: nil, soundingEndNs: nil)
        case .noteOff:
            let p = Int(e.pitch!)
            held[p] = nil
            guard var s = open[p] else { return }
            s.releaseNs = e.monotonicNs
            if sustainDown { open[p] = s; sustained.insert(p) } else { s.soundingEndNs = e.monotonicNs; completed.append(s); open[p] = nil }
        case .controlChange:
            let c = e.controller!, v = e.value!
            pedal[c] = v                        // continuous value preserved (half-pedal unknown)
            if c == 64 && v < 64 {
                for p in sustained { if var s = open[p] { s.soundingEndNs = e.monotonicNs; completed.append(s); open[p] = nil } }
                sustained.removeAll()
            }
        case .other: break
        }
    }

    /// On disconnect / interruption: release everything (All Notes Off semantics).
    public mutating func allNotesOff(at ns: UInt64) {
        for (p, var s) in open { s.releaseNs = s.releaseNs ?? ns; s.soundingEndNs = ns; completed.append(s); open[p] = nil }
        held.removeAll(); sustained.removeAll(); pedal[64] = 0
    }
}

// MARK: - Connection state (spec §8)

public enum ConnectionState: String, Codable { case disconnected, detected, verified, reconnecting, error }

public struct MIDISourceInfo: Hashable, Codable {
    public let uniqueID: Int32
    public let name: String
    public init(uniqueID: Int32, name: String) { self.uniqueID = uniqueID; self.name = name }
    public var looksLikeYamahaPiano: Bool { name.localizedCaseInsensitiveContains("yamaha") || name.localizedCaseInsensitiveContains("digital piano") || name.uppercased().contains("YDP") }
}

/// Pure state machine; the CoreMIDI transport feeds it scan results and events.
/// "verified" only after a real hardware note is received (never from demo/test events).
public struct ConnectionMonitor {
    public private(set) var state: ConnectionState = .disconnected
    public private(set) var sources: [MIDISourceInfo] = []
    public private(set) var connected: Set<Int32> = []
    public private(set) var selected: MIDISourceInfo?
    public var preferred: MIDISourceInfo?
    public private(set) var needsUserChoice = false
    public private(set) var lastError: String?

    public init(preferred: MIDISourceInfo? = nil) { self.preferred = preferred }

    /// Returns sources to connect / disconnect. Never connects the same uniqueID twice.
    public mutating func scan(_ found: [MIDISourceInfo]) -> (connect: [MIDISourceInfo], disconnect: [Int32]) {
        var dedup: [Int32: MIDISourceInfo] = [:]
        for s in found { dedup[s.uniqueID] = s }
        sources = dedup.values.sorted { $0.name < $1.name }
        let wasConnected = !connected.isEmpty
        var target: MIDISourceInfo?
        if let p = preferred, let m = sources.first(where: { $0.uniqueID == p.uniqueID }) ?? sources.first(where: { $0.name == p.name }) {
            target = m
        } else if sources.count == 1 {
            target = sources[0]
        } else if sources.count > 1 {
            let pianos = sources.filter(\.looksLikeYamahaPiano)
            target = pianos.count == 1 ? pianos[0] : nil
        }
        needsUserChoice = target == nil && sources.count > 1
        var connect: [MIDISourceInfo] = []
        var disconnect: [Int32] = []
        for id in connected where id != target?.uniqueID { disconnect.append(id) }
        if let t = target, !connected.contains(t.uniqueID) { connect.append(t) }
        connected = target.map { [$0.uniqueID] } ?? []
        if target == nil {
            state = sources.isEmpty ? (wasConnected ? .reconnecting : .disconnected) : .detected
            if sources.isEmpty && wasConnected { state = .disconnected }
        } else if target?.uniqueID != selected?.uniqueID || state == .disconnected || state == .reconnecting || state == .error {
            state = .detected   // re-verification required after any (re)connection
        }
        selected = target
        return (connect, disconnect)
    }

    public mutating func choose(_ s: MIDISourceInfo) { preferred = s; needsUserChoice = false }

    public mutating func received(_ e: MIDIEventRecord) {
        guard e.origin == .hardware, connected.contains(e.sourceID) else { return }
        if e.type == .noteOn, state == .detected || state == .reconnecting { state = .verified }
    }

    public mutating func sourceRemoved() { state = connected.isEmpty ? .disconnected : .reconnecting }
    public mutating func failed(_ message: String) { state = .error; lastError = message }

    public var userLabelKo: String {
        switch state {
        case .disconnected: return "피아노 연결 안 됨"
        case .detected: return "피아노 감지됨 · 건반을 하나 눌러 확인하세요"
        case .verified: return "피아노 입력 확인됨"
        case .reconnecting: return "다시 연결 중"
        case .error: return "연결 오류"
        }
    }
}
