import Foundation
import AVFoundation
import MoonlightCore

/// Demo playback + metronome. The user's own playing is never monitored through the app.
/// On the iPad's built-in speaker the metronome stays silent by default (visual beat instead);
/// demo playback (듣기) is user-initiated and plays through any route, including the speaker.
final class AudioService {
    private let engine = AVAudioEngine()
    /// Several samplers share the notes: one AUSampler plays only about 32 voices (fewer with stereo
    /// samples and release tails) and silently steals the rest, which dropped notes in chords and fast
    /// pedalled passages. Each strike goes to the least busy sampler; its note-off follows it there.
    private let samplers = (0..<4).map { _ in AVAudioUnitSampler() }
    private var sampler: AVAudioUnitSampler { samplers[0] }      // metronome click
    private let submix = AVAudioMixerNode()
    private let reverb = AVAudioUnitReverb()
    private let lock = NSLock()
    private var owner: [UInt8: Int] = [:]                        // sounding pitch -> sampler
    private var recent: [[TimeInterval]] = Array(repeating: [], count: 4)   // strike times per sampler
    private var started = false
    private var demoTimers: [DispatchWorkItem] = []
    var allowSpeaker = false
    var demoVolume: Float = 0.8 { didSet { samplers.forEach { $0.volume = demoVolume } } }

    struct RouteInfo { let outputs: [String]; let isUSBAudio: Bool; let isBuiltInSpeaker: Bool; let isHeadphones: Bool }

    func route() -> RouteInfo {
        let outs = AVAudioSession.sharedInstance().currentRoute.outputs
        return RouteInfo(outputs: outs.map { "\($0.portName) (\($0.portType.rawValue))" },
                         isUSBAudio: outs.contains { $0.portType == .usbAudio },
                         isBuiltInSpeaker: outs.contains { $0.portType == .builtInSpeaker },
                         isHeadphones: outs.contains { $0.portType == .headphones || $0.portType == .bluetoothA2DP })
    }

    var canMakeSound: Bool { !route().isBuiltInSpeaker || allowSpeaker }

    func start() throws {
        guard !started else { return }
        let s = AVAudioSession.sharedInstance()
        // .playback (not mixable) with the `audio` background mode: 감상 keeps playing with the screen off and
        // shows on the lock screen / Control Center (a mixable session gets no Now Playing controls)
        try s.setCategory(.playback, mode: .default, options: [])
        // Sampler notes start at the next audio buffer: the default ~23 ms buffer made fast even notes
        // (Moonlight III sixteenths, 94 ms apart) audibly uneven between the hands. 5 ms keeps them on the grid.
        try? s.setPreferredIOBufferDuration(0.005)
        try s.setActive(true)
        samplers.forEach { engine.attach($0) }
        engine.attach(submix)
        engine.attach(reverb)
        // a little room around the piano: a dry sampler is what makes playback sound "electronic"
        reverb.loadFactoryPreset(.mediumHall)
        reverb.wetDryMix = 16
        for x in samplers { engine.connect(x, to: submix, format: nil) }
        engine.connect(submix, to: reverb, format: nil)
        engine.connect(reverb, to: engine.mainMixerNode, format: nil)
        try engine.start()
        observeInterruptions()
        // Grand piano from GeneralUser GS (S. Christian Collins, free for use in software; only the piano
        // preset is bundled, tools/sound/extract_sf2_preset.py). Falls back to the system instrument.
        if let url = Bundle.main.url(forResource: "GeneralUser-Piano", withExtension: "sf2") {
            for x in samplers {
                try? x.loadSoundBankInstrument(at: url, program: 0, bankMSB: UInt8(kAUSampler_DefaultMelodicBankMSB),
                                               bankLSB: UInt8(kAUSampler_DefaultBankLSB))
            }
        }
        started = true
    }

    func play(_ events: [MIDIEventRecord], midiOut: ((MIDIEventRecord) -> Void)? = nil, onFinish: @escaping () -> Void) {
        stop()
        guard let first = events.first else { onFinish(); return }
        let useOut = midiOut != nil
        if !useOut && !canMakeSound { onFinish(); return }
        try? start()
        for e in events {
            let delay = Double(e.monotonicNs - first.monotonicNs) / 1e9
            let item = DispatchWorkItem { [weak self] in
                if let out = midiOut { out(e); return }
                guard let self = self, let p = e.pitch else { return }
                if e.type == .noteOn { self.noteOn(p, e.velocity ?? 64) }
                else if e.type == .noteOff { self.noteOff(p) }
            }
            demoTimers.append(item)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        }
        let end = Double(events.last!.monotonicNs - first.monotonicNs) / 1e9 + 0.2
        let fin = DispatchWorkItem { onFinish() }
        demoTimers.append(fin)
        DispatchQueue.main.asyncAfter(deadline: .now() + end, execute: fin)
    }

    /// Raw MIDI 1.0 message to the iPad sampler (from PlaybackEngine's queue).
    func handle(_ b: [UInt8]) {
        guard b.count >= 3 else { return }
        guard started else { return }   // AppModel starts the engine before playback
        switch b[0] & 0xF0 {
        case 0x90: if b[2] == 0 { noteOff(b[1]) } else { noteOn(b[1], b[2]) }
        case 0x80: noteOff(b[1])
        case 0xB0: samplers.forEach { $0.sendController(b[1], withValue: b[2], onChannel: 0) }
        default: break
        }
    }

    private func noteOn(_ p: UInt8, _ v: UInt8) {
        lock.lock(); defer { lock.unlock() }
        if let o = owner[p] { samplers[o].stopNote(p, onChannel: 0) }   // a key sounds once
        let now = ProcessInfo.processInfo.systemUptime
        for i in recent.indices { recent[i].removeAll { now - $0 > 2.0 } }
        let i = recent.indices.min { recent[$0].count < recent[$1].count } ?? 0
        recent[i].append(now)
        owner[p] = i
        samplers[i].startNote(p, withVelocity: v, onChannel: 0)
    }

    private func noteOff(_ p: UInt8) {
        lock.lock(); defer { lock.unlock() }
        guard let o = owner.removeValue(forKey: p) else { return }
        samplers[o].stopNote(p, onChannel: 0)
    }

    func click(accent: Bool) {
        guard canMakeSound else { return }
        try? start()
        let p: UInt8 = accent ? 96 : 89
        sampler.startNote(p, withVelocity: accent ? 70 : 45, onChannel: 9)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.sampler.stopNote(p, onChannel: 9) }
    }

    /// A phone call or Siri stops the engine; start it again when the interruption ends (or the route
    /// changes, e.g. headphones unplugged), so playback in the background does not fall silent for good.
    private var observing = false
    private func observeInterruptions() {
        guard !observing else { return }
        observing = true
        let nc = NotificationCenter.default
        nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            guard let self, let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .ended else { return }
            self.resume()
        }
        nc.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in self?.resume() }
    }
    private func resume() {
        try? AVAudioSession.sharedInstance().setActive(true)
        if !engine.isRunning { try? engine.start() }
    }

    /// Keeps the audio engine (and with it the app) running in the background while the connected piano
    /// plays 감상 over MIDI: the engine outputs silence, which is what lets iOS keep the timer alive.
    func keepAlive() { try? start(); resume() }

    /// Stop demo and silence everything (All Notes Off).
    func stop() {
        demoTimers.forEach { $0.cancel() }; demoTimers = []
        lock.lock(); owner = [:]; lock.unlock()
        for x in samplers {
            for p in UInt8(21)...UInt8(108) { x.stopNote(p, onChannel: 0) }
            x.sendController(64, withValue: 0, onChannel: 0)
        }
    }
}
