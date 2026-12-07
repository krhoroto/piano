import Foundation
import MoonlightCore

/// Plays a rendered `Performance` through the iPad synth or the connected piano (MIDI out).
/// A 2 ms high-priority timer dispatches the messages that are due, so a whole movement
/// (thousands of notes) costs no more than a phrase. The UI reads `elapsed()` to follow along.
/// Timing: the piano gets each message a little ahead with a CoreMIDI timestamp (the driver plays it
/// on time, so timer wake-up jitter never reaches the strings); the iPad sampler runs with a 5 ms
/// audio buffer (AudioService), so a note lands at most one short buffer late instead of up to 23 ms.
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

    var sendMIDI: ((_ bytes: [UInt8], _ hostTime: UInt64) -> Void)?   // to the piano; hostTime 0 = now
    var synth: ((_ bytes: [UInt8]) -> Void)?         // to the iPad sampler
    var silenceMIDI: (() -> Void)?
    var silenceSynth: (() -> Void)?

    /// Seconds into the performance (nil when stopped).
    func elapsed() -> Double? {
        guard isPlaying else { return nil }
        return max(offset, offset + ProcessInfo.processInfo.systemUptime - startUptime)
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
        // a short lead-in: the first notes must not land while the audio engine/route is still waking up
        queue.sync { startUptime = ProcessInfo.processInfo.systemUptime + Self.leadIn }
        isPlaying = true
        let t = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        t.schedule(deadline: .now(), repeating: .milliseconds(2), leeway: .microseconds(500))
        t.setEventHandler { [weak self] in self?.pump() }
        timer = t
        t.resume()
    }

    private func pump() {
        let now = offset + ProcessInfo.processInfo.systemUptime - startUptime
        let ahead = sink == .piano ? Self.midiLookahead : 0
        while next < messages.count, messages[next].sec <= now + ahead {
            let m = messages[next]
            if sink == .piano {
                sendMIDI?(m.bytes, Self.hostTime(after: max(0, m.sec - now)))
            } else {
                emit(m.bytes)
            }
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
        case .piano: sendMIDI?(bytes, 0)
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

    static let midiLookahead = 0.02
    static let leadIn = 0.15
    private static let timebase: mach_timebase_info_data_t = { var i = mach_timebase_info_data_t(); mach_timebase_info(&i); return i }()
    /// mach host time `sec` seconds from now (CoreMIDI timestamps are host time).
    static func hostTime(after sec: Double) -> UInt64 {
        let ns = UInt64(sec * 1e9)
        return mach_absolute_time() + ns * UInt64(timebase.denom) / UInt64(timebase.numer)
    }

    private func silence() {
        switch sink {
        case .piano: silenceMIDI?()
        case .iPad: silenceSynth?()
        case .silent: break
        }
    }
}
