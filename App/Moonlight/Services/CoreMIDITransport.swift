import Foundation
import CoreMIDI
import MoonlightCore

/// Phase 0 transport: scans USB MIDI sources, connects exactly one (no duplicate sources),
/// rescans on endpoint notifications / foreground / wake, and forwards parsed events.
/// The MIDI callback does no UI, disk or analysis work: it only parses and enqueues.
final class CoreMIDITransport {
    private var client = MIDIClientRef()
    private var inPort = MIDIPortRef()
    private var outPort = MIDIPortRef()
    private var connectedRefs: [Int32: MIDIEndpointRef] = [:]
    private var parsers: [Int32: MIDI1StreamParser] = [:]
    private let parseQueue = DispatchQueue(label: "moonlight.midi.parse", qos: .userInteractive)

    /// Delivered on the main queue (the session coordinator / UI are main-actor bound).
    var onEvents: (([MIDIEventRecord]) -> Void)?
    var onSourcesChanged: (([MIDISourceInfo]) -> Void)?
    var onError: ((String) -> Void)?

    func start() {
        guard client == 0 else { rescan(); return }
        var status = MIDIClientCreateWithBlock("Moonlight" as CFString, &client) { [weak self] notePtr in
            let id = notePtr.pointee.messageID
            if id == .msgSetupChanged || id == .msgObjectAdded || id == .msgObjectRemoved {
                DispatchQueue.main.async { self?.rescan() }
            }
        }
        guard status == noErr else { onError?("MIDI 클라이언트 생성 실패 (\(status))"); return }
        status = MIDIInputPortCreateWithProtocol(client, "Moonlight In" as CFString, ._1_0, &inPort) { [weak self] listPtr, srcRefCon in
            self?.receive(listPtr, srcRefCon)
        }
        guard status == noErr else { onError?("MIDI 입력 포트 생성 실패 (\(status))"); return }
        MIDIOutputPortCreate(client, "Moonlight Out" as CFString, &outPort)
        rescan()
    }

    func rescan() {
        var found: [MIDISourceInfo] = []
        for i in 0..<MIDIGetNumberOfSources() {
            let src = MIDIGetSource(i)
            var uid: Int32 = 0
            MIDIObjectGetIntegerProperty(src, kMIDIPropertyUniqueID, &uid)
            var name: Unmanaged<CFString>?
            MIDIObjectGetStringProperty(src, kMIDIPropertyDisplayName, &name)
            found.append(MIDISourceInfo(uniqueID: uid, name: (name?.takeRetainedValue() as String?) ?? "MIDI \(i)"))
        }
        onSourcesChanged?(found)
    }

    /// Called by the model after ConnectionMonitor.scan decided what to (dis)connect.
    func apply(connect: [MIDISourceInfo], disconnect: [Int32]) {
        for id in disconnect {
            if let ref = connectedRefs[id] { MIDIPortDisconnectSource(inPort, ref) }
            connectedRefs[id] = nil; parsers[id] = nil
        }
        for s in connect where connectedRefs[s.uniqueID] == nil {
            var obj = MIDIObjectRef(); var type = MIDIObjectType.source
            guard MIDIObjectFindByUniqueID(s.uniqueID, &obj, &type) == noErr else { continue }
            let ref = MIDIEndpointRef(obj)
            let ctx = UnsafeMutableRawPointer(bitPattern: Int(UInt32(bitPattern: s.uniqueID)) + 1)  // refCon carries the source uniqueID
            if MIDIPortConnectSource(inPort, ref, ctx) == noErr {
                connectedRefs[s.uniqueID] = ref
                parsers[s.uniqueID] = MIDI1StreamParser(sourceID: s.uniqueID, origin: .hardware)
            }
        }
    }

    private func receive(_ listPtr: UnsafePointer<MIDIEventList>, _ ctx: UnsafeMutableRawPointer?) {
        let uid = Int32(bitPattern: UInt32(truncatingIfNeeded: Int(bitPattern: ctx) - 1))
        var batches: [(UInt64, [UInt8])] = []
        for packet in listPtr.unsafeSequence() {
            let ts = packet.pointee.timeStamp == 0 ? mach_absolute_time() : packet.pointee.timeStamp
            let words = packet.words()
            var bytes: [UInt8] = []
            for w in words { if let b = MIDI1StreamParser.bytes(fromUMP: w) { bytes += b } }
            batches.append((Self.nanos(ts), bytes))
        }
        parseQueue.async { [weak self] in
            guard let self = self, var p = self.parsers[uid] else { return }
            var out: [MIDIEventRecord] = []
            for (ns, bytes) in batches { out += p.feed(bytes, timestampNs: ns) }
            self.parsers[uid] = p
            if !out.isEmpty { DispatchQueue.main.async { self.onEvents?(out) } }
        }
    }

    // MARK: MIDI out (demo to the piano's own sound, optional)

    func send(_ e: MIDIEventRecord, to destinationName: String?) {
        guard outPort != 0 else { return }
        for i in 0..<MIDIGetNumberOfDestinations() {
            let d = MIDIGetDestination(i)
            var name: Unmanaged<CFString>?
            MIDIObjectGetStringProperty(d, kMIDIPropertyDisplayName, &name)
            let n = (name?.takeRetainedValue() as String?) ?? ""
            if let want = destinationName, n != want { continue }
            var bytes: [UInt8]
            switch e.type {
            case .noteOn: bytes = [0x90 | e.channel, e.pitch ?? 60, e.velocity ?? 64]
            case .noteOff: bytes = [0x80 | e.channel, e.pitch ?? 60, 0]
            case .controlChange: bytes = [0xB0 | e.channel, e.controller ?? 64, e.value ?? 0]
            case .other: continue
            }
            var packetList = MIDIPacketList()
            let pkt = MIDIPacketListInit(&packetList)
            MIDIPacketListAdd(&packetList, MemoryLayout<MIDIPacketList>.size, pkt, 0, bytes.count, bytes)
            MIDISend(outPort, d, &packetList)
        }
    }

    /// Raw MIDI 1.0 bytes to every destination (the connected piano). Called from the playback queue.
    /// hostTime (mach) > 0 asks the driver to deliver it then; 0 = now.
    func sendRaw(_ bytes: [UInt8], at hostTime: UInt64 = 0) {
        guard outPort != 0 else { return }
        var packetList = MIDIPacketList()
        let pkt = MIDIPacketListInit(&packetList)
        MIDIPacketListAdd(&packetList, MemoryLayout<MIDIPacketList>.size, pkt, MIDITimeStamp(hostTime), bytes.count, bytes)
        for i in 0..<MIDIGetNumberOfDestinations() { MIDISend(outPort, MIDIGetDestination(i), &packetList) }
    }

    /// Is there anywhere to send to (the piano's MIDI in)?
    var hasDestination: Bool { MIDIGetNumberOfDestinations() > 0 }

    /// All Notes Off + sustain off on every channel (after demo end / interruption).
    func panic(destinationName: String?) {
        for i in 0..<MIDIGetNumberOfDestinations() { MIDIFlushOutput(MIDIGetDestination(i)) }   // drop timestamped notes not yet played
        for ch in UInt8(0)..<16 {
            send(MIDIEventRecord(monotonicNs: 0, channel: ch, type: .controlChange, controller: 123, value: 0), to: destinationName)
            send(MIDIEventRecord(monotonicNs: 0, channel: ch, type: .controlChange, controller: 64, value: 0), to: destinationName)
        }
    }

    static func nanos(_ machTime: UInt64) -> UInt64 {
        var info = mach_timebase_info_data_t(); mach_timebase_info(&info)
        return machTime * UInt64(info.numer) / UInt64(info.denom)
    }
    static var nowNanos: UInt64 { nanos(mach_absolute_time()) }
}
