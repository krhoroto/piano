import Foundation

public protocol MonotonicClock { var nowSeconds: Double { get } }
public final class FakeClock: MonotonicClock {
    public var nowSeconds: Double
    public init(_ t: Double = 0) { nowSeconds = t }
    public func advance(_ dt: Double) { nowSeconds += dt }
}

public enum SessionState: String, Codable {
    case idle, ready, countIn, playing, evaluating, feedback, completed, paused, interrupted, disconnected
}

public struct Feedback: Codable, Hashable {
    public let good: String
    public let issue: String
    public let next: String
    public let details: [String]       // expandable score details
}

public struct AttemptResult {
    public let summary: AttemptSummary
    public let analysis: AttemptAnalysis?
    public let prescription: Prescription
    public let feedback: Feedback
    public let saved: Bool
}

/// Drives one practice task (spec §3.4). Domain-only; the UI observes `state`.
public final class PracticeSessionCoordinator {
    public private(set) var state: SessionState = .idle
    public let exercise: Exercise
    public let mode: PracticeMode
    public var qpm: Double
    public let beatsPerBar: Int
    public let beatUnit: BeatUnit
    public let protocolID: String?
    public var assistance: Int
    public private(set) var events: [MIDIEventRecord] = []
    public private(set) var wait: WaitModeTracker?
    public private(set) var anchor: Double?
    public private(set) var stateBeforePause: SessionState?
    private let clock: MonotonicClock
    public var countInBeats: Int { mode == .tempo || mode == .assessment ? beatsPerBar : 0 }

    public init(exercise: Exercise, mode: PracticeMode, qpm: Double, beatsPerBar: Int = 4, beatUnit: BeatUnit = .quarter,
                protocolID: String? = nil, assistance: Int = 0, clock: MonotonicClock) {
        self.exercise = exercise; self.mode = mode; self.qpm = qpm; self.beatsPerBar = beatsPerBar; self.beatUnit = beatUnit
        self.protocolID = protocolID; self.assistance = mode == .wait ? max(assistance, 2) : assistance; self.clock = clock
    }

    public func prepare() { events = []; anchor = nil; wait = mode == .wait ? WaitModeTracker(exercise: exercise) : nil; state = .ready }

    /// Tempo/Assessment: explicit count-in; the anchor is the downbeat after the count-in.
    public func startCountIn() {
        guard state == .ready, countInBeats > 0 else { return }
        let beatSec = 60.0 / beatUnit.fromQPM(qpm) * 1 / beatUnit.quarters * beatUnit.quarters
        anchor = clock.nowSeconds + Double(countInBeats) * (60.0 / qpm) * beatUnit.quarters
        _ = beatSec
        state = .countIn
    }

    public func tick() { if state == .countIn, let a = anchor, clock.nowSeconds >= a - 0.25 { state = .playing } }

    /// Hands-free: in `ready`, the first hardware key press starts Wait/Free (not Tempo/Assessment).
    @discardableResult
    public func handle(_ e: MIDIEventRecord) -> WaitModeTracker.Outcome? {
        guard e.origin != .demo else { return nil }                 // demo echo never becomes learning data
        switch state {
        case .ready where mode == .wait || mode == .free:
            if e.type == .noteOn { state = .playing; anchor = e.seconds } else { return nil }
        case .countIn:
            tick(); if state != .playing { events.append(e); return nil }
        case .playing: break
        default: return nil
        }
        events.append(e)
        if mode == .wait, e.type == .noteOn, let p = e.pitch {
            let out = wait!.noteOn(Int(p))
            if out == .finished { state = .evaluating }
            return out
        }
        return nil
    }

    public func pause() { guard state == .playing || state == .countIn || state == .ready else { return }; stateBeforePause = state; state = .paused }
    public func resume() { if state == .paused { state = stateBeforePause == .countIn ? .ready : (stateBeforePause ?? .ready); if state == .playing && mode != .wait && mode != .free { state = .ready; events = [] } } }
    public func interrupt() { if state != .completed { state = .interrupted } }
    public func disconnect() { if state != .completed { state = .disconnected } }
    public func finishPlaying() { if state == .playing { state = .evaluating } }

    /// Evaluate and produce feedback. Disconnected / interrupted attempts are never scored.
    public func evaluate(phraseState: inout PhraseState, now: Date, comfort: Comfort? = nil, targetQPM: Double? = nil,
                         handsSeparateRecentlyOK: Bool = false, isConnectionPhrase: Bool = false,
                         secondsWithoutImprovement: TimeInterval = 0, userConfirmedComfortable: Bool = false) -> AttemptResult {
        let disconnected = state == .disconnected || state == .interrupted
        var analysis: AttemptAnalysis? = nil
        var f1: Double? = nil, rhythm: Double? = nil, extra = 0, low = false, worst: Int? = nil, sync: Double? = nil
        if !disconnected {
            switch mode {
            case .wait:
                let pm = wait!.pitchMetrics
                f1 = wait!.isFinished ? pm.f1 : nil; extra = pm.fp
            case .tempo, .assessment:
                let perf = PerformedNote.from(events: events, includeTestOrigin: true)
                let a = MetricsEngine.analyze(exercise: exercise, performed: perf, qpm: qpm, anchor: anchor ?? 0,
                                              mode: mode == .tempo ? .tempo : .assessmentFixed)
                analysis = a; f1 = a.pitch.f1; rhythm = a.timing?.inToleranceRatio; extra = a.extraNoteCount
                low = a.confidenceLow; worst = a.timing?.worstGroup; sync = a.handSync?.medianAsyncMs
            case .free: break
            }
        }
        let summary = AttemptSummary(date: now, phraseID: exercise.parentPhraseID, protocolID: protocolID, mode: mode, hand: exercise.hand,
                                     qpm: qpm, f1: f1, rhythmInTolerance: rhythm, extraNotes: extra, stopped: disconnected,
                                     assistance: assistance, comfort: comfort, confidenceLow: low || disconnected,
                                     worstGroup: worst, handSyncMs: sync, variant: exercise.variant)
        var ctx = RuleContext(attempt: summary, state: phraseState)
        ctx.connectionFailed = disconnected; ctx.targetQPM = targetQPM; ctx.handsSeparateRecentlyOK = handsSeparateRecentlyOK
        ctx.isConnectionPhrase = isConnectionPhrase; ctx.secondsWithoutImprovement = secondsWithoutImprovement
        ctx.userConfirmedComfortable = userConfirmedComfortable
        ctx.reviewDue = MasteryEngine.isDue(phraseState, now: now)
        let rx = RuleEngine.prescribe(ctx)
        if !disconnected { MasteryEngine.record(summary, into: &phraseState, now: now, target: targetQPM, prescription: rx) }
        state = .feedback
        return AttemptResult(summary: summary, analysis: analysis, prescription: rx,
                             feedback: FeedbackWriter.write(summary, analysis, rx, beatUnit: beatUnit), saved: !disconnected)
    }

    public func complete() { state = .completed }
}

// MARK: - Feedback text (one good thing, one observed issue, one next action)

public enum FeedbackWriter {
    static func pct(_ x: Double) -> String { "\(Int((x * 100).rounded()))%" }

    public static func write(_ s: AttemptSummary, _ a: AttemptAnalysis?, _ rx: Prescription, beatUnit: BeatUnit) -> Feedback {
        var details: [String] = []
        if let a = a {
            details.append("음 정확도(F1) \(a.pitch.f1.map(pct) ?? "판정 없음") · 맞은 음 \(a.pitch.tp) · 빠진 음 \(a.pitch.fn) · 추가 음 \(a.pitch.fp)")
            if let t = a.timing { details.append("박자 허용 범위 내 \(t.inToleranceRatio.map(pct) ?? "-") · 중앙 오차 \(t.medianAbsOnsetErrorMs.map { "\(Int($0))ms" } ?? "-")") }
            if let h = a.handSync?.medianAsyncMs { details.append("양손 동시 타건 차이(중앙값) \(Int(h))ms") }
            details.append("정렬 신뢰도 \(pct(a.alignmentConfidence))")
        }
        let tempo = "\(beatUnit.labelKo)=\(Int(beatUnit.fromQPM(s.qpm).rounded()))"
        switch rx {
        case .stopForPain:
            return Feedback(good: "알려 주셔서 고맙습니다.", issue: "통증이 있을 때는 연습을 멈추는 것이 우선입니다.", next: "오늘은 여기서 쉬어요. 통증이 계속되면 전문가와 상의하세요.", details: details)
        case .restAndStopSpeedWork:
            return Feedback(good: "몸 상태를 알려 주셔서 좋아요.", issue: "긴장이나 피로가 느껴질 때는 빠른 연습을 멈춥니다.", next: "잠깐 쉬고, 원하면 느린 곡이나 자유 연주로 이어가요.", details: details)
        case .withholdJudgment(let reason):
            return Feedback(good: "연주 기록은 저장되지 않았고 점수에도 반영되지 않습니다.", issue: reason, next: "준비되면 다시 시도하거나 구간을 직접 골라 주세요.", details: details)
        default: break
        }
        if s.mode == .free {
            return Feedback(good: "자유 연주를 기록했어요.", issue: "자유 연주는 채점하지 않습니다.", next: "마음에 드는 부분을 더 쳐 보거나 다음 과제로 넘어가요.", details: details)
        }
        let good: String = {
            if let f = s.f1, f >= 0.97 { return "음표가 정확했습니다." }
            if let f = s.f1, f >= 0.85 { return "음표는 거의 맞았습니다." }
            if let r = s.rhythmInTolerance, r >= 0.85 { return "박자 흐름이 안정적이었습니다." }
            if s.mode == .wait { return "끝까지 따라왔습니다." }
            return "끝까지 이어서 연주했습니다."
        }()
        let issue: String = {
            if let a = a, a.pitch.fn > 0, let g = a.missedGroups.first { return "\(g + 1)번째 타건 부근에서 빠진 음이 있었습니다 (빠진 음 \(a.pitch.fn)개)." }
            if let w = s.worstGroup { return "\(w + 1)번째 음 직전 간격이 길어졌습니다." }
            if let r = s.rhythmInTolerance, r < 0.85 { return "박자가 허용 범위를 벗어난 곳이 \(pct(1 - r)) 정도 있었습니다." }
            if s.extraNotes > 0 { return "필요 없는 음이 \(s.extraNotes)개 들어갔습니다." }
            if let h = s.handSyncMs, h > 60 { return "양손 동시 타건이 약 \(Int(h))ms 어긋났습니다." }
            return "눈에 띄는 문제는 관측되지 않았습니다."
        }()
        let next: String = {
            switch rx {
            case .tempoUp(let q): return "두 번 깨끗하게 성공했어요. 속도를 \(beatUnit.labelKo)=\(Int(beatUnit.fromQPM(q).rounded()))로 조금만 올려 볼까요?"
            case .slowDown(let q, _): return "\(beatUnit.labelKo)=\(Int(beatUnit.fromQPM(q).rounded()))로 조금 늦춰서 정확하게 해 봐요."
            case .chunk: return "문제 지점 앞뒤 2~4음만 떼어서 천천히 연결해 볼까요?"
            case .handsSeparate(let p): return p == "P09" ? "손별로는 잘 되니, 같은 박의 동시음부터 양손으로 맞춰 봐요." : "한 손씩 먼저 연습해 볼까요?"
            case .rhythmWork: return "음은 거의 맞으니, 긴-짧은 리듬 변형으로 몇 번 쳐 본 뒤 원래 리듬으로 돌아와요."
            case .chain(let p): return p == "P03" ? "앞 음형부터 하나씩 이어 붙여 봐요." : "뒤쪽 음형부터 거꾸로 연결해 봐요."
            case .speedPlateau(_, let check): return check ? "속도를 올리기 전에, 지금 손이 편안한가요?" : "짧은 구간만 살짝 빠르게 해 보고 쉬어요."
            case .voicing: return "선율만 먼저 노래하듯 치고, 반주는 더 부드럽게 따로 쳐 봐요."
            case .review: return "다음에 힌트 없이 한 번 더 확인할게요."
            case .switchMethod(_, let to, let why): return "\(why) — 다른 방법(\(to))으로 바꿔 볼게요. 건너뛰어도 괜찮아요."
            case .shortDiagnostic: return "짧게 한 번 더 들려 주세요."
            case .repeatSame: return "같은 속도(\(tempo))로 한 번 더 해 볼까요?"
            default: return "다음 과제로 넘어가요."
            }
        }()
        return Feedback(good: good, issue: issue, next: next, details: details)
    }
}

// MARK: - Demo playback schedule (MIDI 시범)

public enum DemoScheduler {
    /// Note events for the selected hand/range/tempo. Tagged origin=.demo so they are never scored.
    public static func events(for notes: [ScoreNote], hand: HandSelection, qpm: Double, startAt t0: Double = 0) -> [MIDIEventRecord] {
        let sel = notes.filter { n in
            guard !n.tieContinuation else { return false }
            switch hand { case .both: return true; case .right: return n.hand == .R; case .left: return n.hand == .L }
        }
        let start = notes.map(\.onset).min() ?? .zero
        let spq = 60.0 / qpm
        var out: [MIDIEventRecord] = []
        for n in sel {
            var dur = n.duration.double
            // extend through tie chain
            if n.tieStart { dur += notes.filter { $0.tieContinuation && $0.pitch == n.pitch && $0.onset == n.onset + n.duration }.map(\.duration.double).first ?? 0 }
            let on = t0 + (n.onset - start).double * spq - (n.grace ? 0.06 : 0)
            let off = on + max(0.05, (n.grace ? 0.05 : dur * spq * 0.95))
            out.append(.noteOn(n.pitch, 64, at: max(0, on), origin: .demo))
            out.append(.noteOff(n.pitch, at: max(0, off), origin: .demo))
        }
        return out.sorted { $0.monotonicNs < $1.monotonicNs }
    }
}
