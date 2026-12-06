import Foundation
import MoonlightCore

/// Plays a rendered `Performance` through the iPad synth or the connected piano (MIDI out).
/// A 4 ms high-priority timer dispatches the messages that are due, so a whole movement
/// (thousands of notes) costs no more than a phrase. The UI reads `elapsed()` to follow along.
final class PlaybackEngine: ObservableObject {
    enum Sink: Equatable { case iPad, piano, silent }

    @Published private(set) var isPlaying = false
    @Published private(set) var performance: Performance?
    @Published private(set) var sink: Sink = .iPad

    private var messages: [(sec: Double, bytes: [UInt8])] = []
    private var next = 0
    private var startUptime: TimeInterval = 0
    private var offset: Double = 0                   // seconds into the performance at start
    private var timer: DispatchSourceTimer?
    private let queue = DispatchQueue(label: "moonlight.playback", qos: .userInteractive)
    private var onFinish: (() -> Void)?

    var sendMIDI: (([UInt8]) -> Void)?               // to the piano
    var synth: ((_ bytes: [UInt8]) -> Void)?         // to the iPad sampler
    var silenceMIDI: (() -> Void)?
    var silenceSynth: (() -> Void)?

    /// Seconds into the performance (nil when stopped).
    func elapsed() -> Double? {
        guard isPlaying else { return nil }
        return offset + ProcessInfo.processInfo.systemUptime - startUptime
    }

    func play(_ p: Performance, sink: Sink, from: Double = 0, onFinish: (() -> Void)? = nil) {
        stop()
        performance = p
        self.sink = sink
        // the iPad sampler gets the pedal played into note lengths and a voice limit (Performance.samplerMessages)
        let msgs = sink == .iPad ? p.samplerMessages() : p.midiMessages()
        queue.sync {
            messages = msgs
            offset = from
            next = msgs.firstIndex { $0.sec >= from } ?? msgs.count
        }
        // re-press the pedal if we start in the middle of a pedalled passage
        if from > 0, sink != .iPad, let lastPedal = p.pedals.last(where: { $0.atSec < from }), lastPedal.down {
            emit([0xB0, 64, 127])
        }
        self.onFinish = onFinish
        queue.sync { startUptime = ProcessInfo.processInfo.systemUptime }
        isPlaying = true
        let t = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        t.schedule(deadline: .now(), repeating: .milliseconds(4), leeway: .milliseconds(1))
        t.setEventHandler { [weak self] in self?.pump() }
        timer = t
        t.resume()
    }

    private func pump() {
        let now = offset + ProcessInfo.processInfo.systemUptime - startUptime
        while next < messages.count, messages[next].sec <= now {
            emit(messages[next].bytes)
            next += 1
        }
        if next >= messages.count {
            timer?.cancel(); timer = nil
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.isPlaying else { return }
                self.isPlaying = false
                self.silence()
                let f = self.onFinish; self.onFinish = nil
                f?()
            }
        }
    }

    private func emit(_ bytes: [UInt8]) {
        switch sink {
        case .piano: sendMIDI?(bytes)
        case .iPad: synth?(bytes)
        case .silent: break
        }
    }

    /// Stops and silences (All Notes Off, pedal up). Calls no completion.
    func stop() {
        timer?.cancel(); timer = nil
        queue.sync {}                                  // let an in-flight pump finish
        let was = isPlaying
        isPlaying = false
        onFinish = nil
        if was { silence() }
    }

    private func silence() {
        switch sink {
        case .piano: silenceMIDI?()
        case .iPad: silenceSynth?()
        case .silent: break
        }
    }
}
