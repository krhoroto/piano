import Foundation
import AVFoundation
import MoonlightCore

/// Demo playback + metronome. The user's own playing is never monitored through the app.
/// On the iPad's built-in speaker the metronome stays silent by default (visual beat instead);
/// demo playback (듣기) is user-initiated and plays through any route, including the speaker.
final class AudioService {
    private let engine = AVAudioEngine()
    private let sampler = AVAudioUnitSampler()
    private let reverb = AVAudioUnitReverb()
    private var started = false
    private var demoTimers: [DispatchWorkItem] = []
    var allowSpeaker = false
    var demoVolume: Float = 0.8 { didSet { sampler.volume = demoVolume } }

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
        try s.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try s.setActive(true)
        engine.attach(sampler)
        engine.attach(reverb)
        // a little room around the piano: a dry sampler is what makes playback sound "electronic"
        reverb.loadFactoryPreset(.mediumHall)
        reverb.wetDryMix = 16
        engine.connect(sampler, to: reverb, format: nil)
        engine.connect(reverb, to: engine.mainMixerNode, format: nil)
        try engine.start()
        // Grand piano from GeneralUser GS (S. Christian Collins, free for use in software; only the piano
        // preset is bundled, tools/sound/extract_sf2_preset.py). Falls back to the system instrument.
        if let url = Bundle.main.url(forResource: "GeneralUser-Piano", withExtension: "sf2") {
            try? sampler.loadSoundBankInstrument(at: url, program: 0, bankMSB: UInt8(kAUSampler_DefaultMelodicBankMSB),
                                                 bankLSB: UInt8(kAUSampler_DefaultBankLSB))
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
                if e.type == .noteOn { self.sampler.startNote(p, withVelocity: e.velocity ?? 64, onChannel: 0) }
                else if e.type == .noteOff { self.sampler.stopNote(p, onChannel: 0) }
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
        case 0x90: sampler.startNote(b[1], withVelocity: b[2], onChannel: 0)
        case 0x80: sampler.stopNote(b[1], onChannel: 0)
        case 0xB0: sampler.sendController(b[1], withValue: b[2], onChannel: 0)
        default: break
        }
    }

    func click(accent: Bool) {
        guard canMakeSound else { return }
        try? start()
        let p: UInt8 = accent ? 96 : 89
        sampler.startNote(p, withVelocity: accent ? 70 : 45, onChannel: 9)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.sampler.stopNote(p, onChannel: 9) }
    }

    /// Stop demo and silence everything (All Notes Off).
    func stop() {
        demoTimers.forEach { $0.cancel() }; demoTimers = []
        for p in UInt8(21)...UInt8(108) { sampler.stopNote(p, onChannel: 0) }
        sampler.sendController(64, withValue: 0, onChannel: 0)
    }
}
