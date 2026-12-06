import Foundation

public struct AppSettings: Codable, Hashable {
    public var dailyMinutes = 15
    public var reminder = ReminderSettings()
    public var preferredDevice: MIDISourceInfo?
    public var metronomeVolume: Double = 0.6
    public var demoVolume: Double = 0.8
    public var demoOutput: DemoOutput = .auto
    public var showKeyboardGuide = true
    public var showEditionFingering = true
    public var latencyCalibrationMs: Double? = nil     // only set after a measured calibration
    public var developerMode = false                   // shows pending (unverified) content
    public var keepRawMIDI = false
    public var dataExportVersion = 1
    public init() {}
}

/// Where 듣기 / 감상 sound comes from. `auto` = the connected piano's own sound when a piano is
/// connected (MIDI out), otherwise the iPad.
public enum DemoOutput: String, Codable, CaseIterable { case auto, appSynth, pianoMIDIOut, silentVisual }

/// Everything the app persists. Versioned for migration (T17).
public struct AppData: Codable {
    public static let currentSchema = 3
    public var schemaVersion = AppData.currentSchema
    public var createdAt = Date()
    public var settings = AppSettings()
    public var onboardingDone = false
    public var phraseStates: [String: PhraseState] = [:]
    public var skillEvidence: [String: SkillEvidence] = [:]
    public var streak = StreakState()
    public var plans: [String: LessonPlan] = [:]
    public var recordings: [Recording] = []
    public var painReportedAt: Date?
    public init() {}
}

public struct Recording: Codable, Hashable, Identifiable {
    public var id: String
    public var date: Date
    public var phraseID: String?
    public var title: String
    public var events: [MIDIEventRecord]   // compact: hardware note/pedal events only
    public init(id: String, date: Date, phraseID: String?, title: String, events: [MIDIEventRecord]) {
        self.id = id; self.date = date; self.phraseID = phraseID; self.title = title; self.events = events
    }
}

public enum PersistenceError: Error, Equatable { case checksumMismatch, unsupportedSchema(Int), corrupt(String) }

/// Atomic JSON store with migration. File I/O failures are surfaced, never swallowed.
public final class JSONStore {
    public let url: URL
    public init(url: URL) { self.url = url }

    public func load() throws -> AppData {
        guard FileManager.default.fileExists(atPath: url.path) else { return AppData() }
        let data = try Data(contentsOf: url)
        return try Migration.decode(data)
    }

    public func save(_ d: AppData) throws {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601; enc.outputFormatting = [.sortedKeys]
        let data = try enc.encode(d)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: [.atomic])
    }
}

public enum Migration {
    /// v1 → v2: `phraseProgress` (stage only) became `phraseStates`; settings gained demoOutput.
    public static func decode(_ data: Data) throws -> AppData {
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw PersistenceError.corrupt("not an object") }
        let v = obj["schemaVersion"] as? Int ?? 1
        if v > AppData.currentSchema { throw PersistenceError.unsupportedSchema(v) }
        if v == AppData.currentSchema { return try dec.decode(AppData.self, from: data) }
        if v == 2 {
            // v2 → v3: 듣기 defaults to the piano's own sound when a piano is connected ("auto").
            // Only the untouched default (appSynth) moves; an explicit piano / silent choice is kept.
            var o = obj
            var settings = o["settings"] as? [String: Any] ?? [:]
            if (settings["demoOutput"] as? String) == "appSynth" { settings["demoOutput"] = "auto" }
            o["settings"] = settings
            o["schemaVersion"] = AppData.currentSchema
            return try dec.decode(AppData.self, from: JSONSerialization.data(withJSONObject: o))
        }
        // v1 migration
        var out = AppData()
        if let created = obj["createdAt"] as? String, let d = ISO8601DateFormatter().date(from: created) { out.createdAt = d }
        out.onboardingDone = obj["onboardingDone"] as? Bool ?? false
        if let prog = obj["phraseProgress"] as? [String: Int] {
            for (pid, stage) in prog {
                var s = PhraseState(phraseID: pid)
                s.stage = MasteryStage(rawValue: stage) ?? .unlearned
                out.phraseStates[pid] = s
            }
        }
        if let st = obj["streak"], let sd = try? JSONSerialization.data(withJSONObject: st) {
            out.streak = (try? dec.decode(StreakState.self, from: sd)) ?? StreakState()
        }
        if let mins = (obj["settings"] as? [String: Any])?["dailyMinutes"] as? Int { out.settings.dailyMinutes = mins }
        return out
    }
}

// MARK: - Export / restore (T12)

public struct ExportBundle: Codable {
    public var format = "moonlight-export"
    public var exportVersion = 1
    public var appSchema: Int
    public var exportedAt: Date
    public var payloadSHA256: String
    public var payload: Data         // JSON-encoded AppData
}

public enum BackupService {
    public static func export(_ d: AppData, now: Date = Date()) throws -> Data {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601; enc.outputFormatting = [.sortedKeys]
        let payload = try enc.encode(d)
        let b = ExportBundle(appSchema: d.schemaVersion, exportedAt: now, payloadSHA256: SHA256.hex(payload), payload: payload)
        return try enc.encode(b)
    }

    public static func decodeBundle(_ data: Data) throws -> AppData {
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        let b: ExportBundle
        do { b = try dec.decode(ExportBundle.self, from: data) } catch { throw PersistenceError.corrupt("not a Moonlight export") }
        guard b.format == "moonlight-export" else { throw PersistenceError.corrupt("format") }
        guard SHA256.hex(b.payload) == b.payloadSHA256 else { throw PersistenceError.checksumMismatch }
        return try Migration.decode(b.payload)
    }

    /// Merge by IDs: newer phrase state wins, day logs merged by session id (no duplicate days),
    /// recordings deduplicated. Caller must confirm with the user before replacing (overwrite=true).
    public static func restore(_ incoming: AppData, into current: AppData, overwrite: Bool) -> AppData {
        if overwrite { return incoming }
        var out = current
        for (k, s) in incoming.phraseStates {
            if let c = out.phraseStates[k], (c.updatedAt ?? .distantPast) >= (s.updatedAt ?? .distantPast) { continue }
            out.phraseStates[k] = s
        }
        for (_, log) in incoming.streak.logs {
            for s in log.sessions { out.streak.add(s) }
            if log.frozen && out.streak.logs[log.localDate] == nil { out.streak.logs[log.localDate] = log }
        }
        let have = Set(out.recordings.map(\.id))
        out.recordings += incoming.recordings.filter { !have.contains($0.id) }
        for (k, v) in incoming.skillEvidence where out.skillEvidence[k] == nil { out.skillEvidence[k] = v }
        out.onboardingDone = out.onboardingDone || incoming.onboardingDone
        return out
    }
}

// MARK: - Standard MIDI File (type 0) for replay/export

public enum SMF {
    public static func write(_ events: [MIDIEventRecord], ticksPerQuarter: UInt16 = 480, qpm: Double = 120) -> Data {
        let evs = events.filter { $0.type != .other }.sorted { $0.monotonicNs < $1.monotonicNs }
        let t0 = evs.first?.monotonicNs ?? 0
        let ticksPerSec = Double(ticksPerQuarter) * qpm / 60
        var track: [UInt8] = []
        let usPerQ = UInt32(60_000_000 / qpm)
        track += [0x00, 0xFF, 0x51, 0x03, UInt8(usPerQ >> 16 & 0xFF), UInt8(usPerQ >> 8 & 0xFF), UInt8(usPerQ & 0xFF)]
        var lastTick = 0
        for e in evs {
            let tick = Int((Double(e.monotonicNs - t0) / 1e9 * ticksPerSec).rounded())
            track += vlq(max(0, tick - lastTick)); lastTick = tick
            let ch = e.channel & 0x0F
            switch e.type {
            case .noteOn: track += [0x90 | ch, e.pitch!, e.velocity ?? 64]
            case .noteOff: track += [0x80 | ch, e.pitch!, 0]
            case .controlChange: track += [0xB0 | ch, e.controller!, e.value ?? 0]
            case .other: break
            }
        }
        track += [0x00, 0xFF, 0x2F, 0x00]
        var d: [UInt8] = Array("MThd".utf8) + be32(6) + [0, 0, 0, 1] + [UInt8(ticksPerQuarter >> 8), UInt8(ticksPerQuarter & 0xFF)]
        d += Array("MTrk".utf8) + be32(UInt32(track.count)) + track
        return Data(d)
    }

    /// Reads type-0/1 files written above (note on/off + CC); times converted with the file tempo.
    public static func read(_ data: Data) throws -> [MIDIEventRecord] {
        let b = [UInt8](data)
        guard b.count > 14, String(bytes: b[0..<4], encoding: .ascii) == "MThd" else { throw PersistenceError.corrupt("not SMF") }
        let tpq = Double(UInt16(b[12]) << 8 | UInt16(b[13]))
        var i = 14
        var out: [MIDIEventRecord] = []
        var usPerQ = 500_000.0
        while i + 8 <= b.count {
            let len = Int(UInt32(b[i + 4]) << 24 | UInt32(b[i + 5]) << 16 | UInt32(b[i + 6]) << 8 | UInt32(b[i + 7]))
            let isTrack = String(bytes: b[i..<i + 4], encoding: .ascii) == "MTrk"
            var j = i + 8; let end = min(j + len, b.count)
            var tick = 0.0; var running: UInt8 = 0; var seconds = 0.0
            while isTrack && j < end {
                var delta = 0
                while j < end { let c = b[j]; j += 1; delta = delta << 7 | Int(c & 0x7F); if c & 0x80 == 0 { break } }
                tick += Double(delta); seconds += Double(delta) / tpq * usPerQ / 1e6
                var st = b[j]
                if st & 0x80 != 0 { j += 1; if st < 0xF0 { running = st } } else { st = running }
                if st == 0xFF {
                    let type = b[j]; j += 1
                    var l = 0; while j < end { let c = b[j]; j += 1; l = l << 7 | Int(c & 0x7F); if c & 0x80 == 0 { break } }
                    if type == 0x51 && l == 3 { usPerQ = Double(UInt32(b[j]) << 16 | UInt32(b[j + 1]) << 8 | UInt32(b[j + 2])) }
                    j += l; continue
                }
                if st == 0xF0 || st == 0xF7 { var l = 0; while j < end { let c = b[j]; j += 1; l = l << 7 | Int(c & 0x7F); if c & 0x80 == 0 { break } }; j += l; continue }
                let kind = st & 0xF0, ch = st & 0x0F
                let need = (kind == 0xC0 || kind == 0xD0) ? 1 : 2
                let d1 = b[j], d2 = need == 2 ? b[j + 1] : 0; j += need
                let ns = UInt64(seconds * 1e9)
                switch kind {
                case 0x90: out.append(MIDIEventRecord(monotonicNs: ns, channel: ch, type: d2 == 0 ? .noteOff : .noteOn, pitch: d1, velocity: d2, origin: .hardware))
                case 0x80: out.append(MIDIEventRecord(monotonicNs: ns, channel: ch, type: .noteOff, pitch: d1, velocity: d2, origin: .hardware))
                case 0xB0: out.append(MIDIEventRecord(monotonicNs: ns, channel: ch, type: .controlChange, controller: d1, value: d2, origin: .hardware))
                default: break
                }
            }
            i = i + 8 + len
        }
        return out
    }

    static func vlq(_ v: Int) -> [UInt8] {
        var v = v; var bytes: [UInt8] = [UInt8(v & 0x7F)]; v >>= 7
        while v > 0 { bytes.insert(UInt8(v & 0x7F) | 0x80, at: 0); v >>= 7 }
        return bytes
    }
    static func be32(_ v: UInt32) -> [UInt8] { [UInt8(v >> 24 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v & 0xFF)] }
}

// MARK: - SHA-256 (portable; CryptoKit is not available on all test platforms)

public enum SHA256 {
    static let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
        0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
        0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
        0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2]

    public static func hex(_ data: Data) -> String {
        var h: [UInt32] = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]
        var msg = [UInt8](data)
        let bitLen = UInt64(msg.count) * 8
        msg.append(0x80)
        while msg.count % 64 != 56 { msg.append(0) }
        for s in stride(from: 56, through: 0, by: -8) { msg.append(UInt8(bitLen >> UInt64(s) & 0xFF)) }
        var w = [UInt32](repeating: 0, count: 64)
        func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 { x >> n | x << (32 - n) }
        for chunk in stride(from: 0, to: msg.count, by: 64) {
            for t in 0..<16 { w[t] = UInt32(msg[chunk + 4 * t]) << 24 | UInt32(msg[chunk + 4 * t + 1]) << 16 | UInt32(msg[chunk + 4 * t + 2]) << 8 | UInt32(msg[chunk + 4 * t + 3]) }
            for t in 16..<64 {
                let s0 = rotr(w[t - 15], 7) ^ rotr(w[t - 15], 18) ^ (w[t - 15] >> 3)
                let s1 = rotr(w[t - 2], 17) ^ rotr(w[t - 2], 19) ^ (w[t - 2] >> 10)
                w[t] = w[t - 16] &+ s0 &+ w[t - 7] &+ s1
            }
            var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7]
            for t in 0..<64 {
                let S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
                let ch = (e & f) ^ (~e & g)
                let t1 = hh &+ S1 &+ ch &+ k[t] &+ w[t]
                let S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
                let maj = (a & b) ^ (a & c) ^ (b & c)
                let t2 = S0 &+ maj
                hh = g; g = f; f = e; e = d &+ t1; d = c; c = b; b = a; a = t1 &+ t2
            }
            h[0] &+= a; h[1] &+= b; h[2] &+= c; h[3] &+= d; h[4] &+= e; h[5] &+= f; h[6] &+= g; h[7] &+= hh
        }
        return h.map { String(format: "%08x", $0) }.joined()
    }
}
