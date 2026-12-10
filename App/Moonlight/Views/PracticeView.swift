import SwiftUI
import WebKit
import MoonlightCore

extension ScoreAsset {
    var movementKo: String { movement == "I" ? "1악장" : movement == "II" ? "2악장" : "3악장" }
}

/// Runs a daily plan task by task (full-screen).
struct LessonRunnerView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State var plan: LessonPlan
    @State private var index = 0
    @State private var started = Date()
    @State private var finished = false

    var body: some View {
        Group {
            if finished || index >= plan.tasks.count {
                SessionSummaryView(plan: plan, started: started) { rating in
                    model.endSession(rating: rating)
                    dismiss()
                }
            } else {
                let task = plan.tasks[index]
                if task.phraseID == nil {
                    FreePlayView(embeddedSeconds: task.seconds, reason: task.reason, taskLabel: "과제 \(index + 1)/\(plan.tasks.count)") { next() }
                } else if let p = model.phrase(task.phraseID!), let s = model.score(for: p.id) {
                    PracticeView(phrase: p, score: s, task: task, taskIndex: index, taskCount: plan.tasks.count,
                                 budgetSeconds: plan.totalSeconds, elapsedStart: started,
                                 onNext: { next() }, onExit: { finished = true })
                        .id(task.id)
                }
            }
        }
    }

    private func next() {
        plan.tasks[index].state = "done"
        index += 1
        plan.resumePointer = index
        model.todayPlan = plan
        if index >= plan.tasks.count { finished = true }
    }
}

/// The practice screen. Layout follows the common pattern of well-made lesson apps:
/// slim header with step progress → notation → one clear instruction → big keyboard → one primary action.
/// Everything secondary (mode, hand, tempo) lives behind "옵션".
struct PracticeView: View {
    @EnvironmentObject var model: AppModel
    let phrase: Phrase
    let score: ScoreAsset
    var task: LessonTask? = nil
    var taskIndex = 0
    var taskCount = 0
    var budgetSeconds = 0
    var elapsedStart = Date()
    var onNext: () -> Void = {}
    var onExit: () -> Void = {}

    @State private var steps: [LessonStep] = []
    @State private var stepIndex = 0
    @State private var doneSteps: Set<Int> = []
    @State private var mode: PracticeMode = .wait
    @State private var hand: HandSelection = .both
    @State private var qpm: Double = 72
    @State private var resultBox: ResultBox?
    @State private var showIntro = false
    @State private var showOptions = false
    @State private var peekKeyboard = false
    @State private var askComfort = false
    @State private var demoPlaying = false
    @State private var listenedOnce = false
    @State private var cursorNoteIDs: [String] = []
    @State private var now = Date()
    @State private var countInBeat = 0
    @State private var lane = LaneClock()
    @State private var laneGroup = -1
    @State private var demoPerf: Performance?
    @State private var showTips = false
    @State private var marking: String?
    @State private var teacher: TeacherFeedback?
    private let timer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    private var coordinator: PracticeSessionCoordinator? { model.session }
    private var protocolInfo: PracticeProtocol? { task.flatMap { t in model.protocols.first { $0.id == t.protocolID } } }
    private var step: LessonStep? { steps.indices.contains(stepIndex) ? steps[stepIndex] : nil }
    private var learned: Bool { model.data.phraseStates[phrase.id]?.firstStableDate != nil }
    private var practicedBefore: Bool { model.data.phraseStates[phrase.id] != nil }
    private var stage: MasteryStage { model.data.phraseStates[phrase.id]?.stage ?? .unlearned }
    private var phraseNotes: [ScoreNote] { score.notes(for: phrase) }
    private var phraseRange: ClosedRange<Int> { phrase.measures[0]...(phrase.measures.last ?? phrase.measures[0]) }
    private var noteByID: [String: ScoreNote] { Dictionary(phraseNotes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }) }
    private var phraseStartQ: Double { phraseNotes.map(\.onset).min()?.double ?? 0 }
    private var showFingers: Bool { model.data.settings.showEditionFingering }

    /// What the score highlights: the notes being played now, or (before starting) the first notes.
    private var scoreCursor: [(id: String, hand: Hand?)] {
        let by = noteByID
        var ids = cursorNoteIDs
        if ids.isEmpty, step?.kind == .play, let c = coordinator, c.state == .ready { ids = c.exercise.groups.first?.noteIDs ?? [] }
        return ids.map { (id: $0, hand: by[$0]?.hand ?? nil) }
    }

    // MARK: Rhythm lane + hands — when, how long, which fingers

    private var compactHeight: Bool { UIScreen.main.bounds.height < 900 && UIScreen.main.bounds.width > UIScreen.main.bounds.height }

    @ViewBuilder private var rhythmRow: some View {
        if step != nil {
            let t = guideTargets
            let fingersR = Set(t.values.filter { $0.hand == .R }.compactMap(\.finger))
            let fingersL = Set(t.values.filter { $0.hand == .L }.compactMap(\.finger))
            HStack(spacing: 10) {
                if showFingers && !compactHeight {
                    HandFingerView(hand: .L, fingers: fingersL, dimmed: hand == .right).frame(width: 84)
                }
                RhythmLaneView(blocks: laneBlocks, clock: lane, beatQ: score.beatUnit.quarters, barQ: score.measureLength.double,
                               firstBarOffsetQ: phraseNotes.min(by: { $0.onset < $1.onset })?.offsetInMeasure.double ?? 0,
                               firstBarNumber: phrase.measures[0],
                               paused: step?.kind == .listen && !demoPlaying,
                               waitingHint: coordinator?.state == .ready ? "첫 음을 누르면 시작" : "누르면 계속")
                if showFingers && !compactHeight {
                    HandFingerView(hand: .R, fingers: fingersR, dimmed: hand == .left).frame(width: 84)
                }
            }
            .frame(height: compactHeight ? 62 : 84)
            .padding(.horizontal).padding(.bottom, 6)
        }
    }

    private var laneBlocks: [LaneBlock] {
        let start = phraseStartQ
        let cont = Dictionary(grouping: phraseNotes.filter(\.tieContinuation), by: { "\($0.pitch)@\($0.onset)" })
        return phraseNotes.filter { $0.isScorableOnset }.map { n in
            var len = n.duration, end = n.onset + n.duration
            while n.tieStart, let c = cont["\(n.pitch)@\(end)"]?.first { len = len + c.duration; end = end + c.duration }
            let active: Bool = {
                switch hand { case .both: return true; case .right: return n.hand == .R; case .left: return n.hand == .L }
            }()
            return LaneBlock(start: n.onset.double - start, length: len.double, hand: n.hand,
                             finger: showFingers ? n.finger : nil, printed: n.fingerIsPrinted, active: active)
        }
    }

    private func syncLane() {
        let rateQ = qpm / 60
        if demoPlaying, let p = demoPerf, let t = model.playback.elapsed(), let pos = p.scorePosition(at: t) {
            lane.set(q: pos - phraseStartQ, rate: rateQ); laneGroup = -3; return
        }
        guard step?.kind == .play, let c = coordinator else { lane.set(q: lane.now(), rate: 0); return }
        let groups = c.exercise.groups
        switch c.state {
        case .ready:
            let first = groups.first?.onset.double ?? 0
            if laneGroup != -2 { lane.set(q: first, rate: 0, limit: (c.mode == .wait || c.mode == .free) ? first : .infinity); laneGroup = -2 }
        case .playing where c.mode == .wait:
            guard let w = c.wait, !w.isFinished, groups.indices.contains(w.current) else { lane.set(q: lane.now(), rate: 0); return }
            if w.current != laneGroup {
                let target = groups[w.current].onset.double
                let prev = w.current > 0 ? groups[w.current - 1].onset.double : target
                let from = min(target, max(lane.now(), prev))
                lane.set(q: from, rate: rateQ, limit: target)
                laneGroup = w.current
            }
        case .countIn, .playing:
            if c.mode == .free { lane.set(q: lane.now(), rate: 0); return }
            if let a = c.anchor { lane.set(q: (SystemClock().nowSeconds - a) * rateQ, rate: rateQ); laneGroup = -4 }
        default:
            lane.set(q: lane.now(), rate: 0)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.4)
            ZStack(alignment: .bottom) {
                ScoreWebView(movement: score.id, focus: phraseRange, cursor: scoreCursor, waiting: missingIDs, follow: true,
                             onTapMarking: { k in withAnimation(.easeOut(duration: 0.2)) { marking = k } }, tappedMarking: marking)
                    .padding(.horizontal, 8)
                    .accessibilityLabel("악보 \(score.movementKo) \(phrase.barsKo)")
                if let k = marking { MarkingCard(key: k) { withAnimation { marking = nil } } }
            }
            .frame(maxHeight: .infinity)
            .layoutPriority(1)
            instruction
            rhythmRow
            keyboardArea
            bottomBar
        }
        .background(Theme.canvas.ignoresSafeArea())
        .overlay {
            if showIntro, let t = task {
                TaskIntroCard(task: t, protocolInfo: protocolInfo, steps: steps, practiced: practicedBefore,
                              phraseLabel: "\(score.movementKo) · \(phrase.barsKo)",
                              onListen: { showIntro = false; jump(to: 0); demo() },
                              onStart: { showIntro = false })
            }
        }
        .onAppear(perform: setup)
        .onReceive(timer) { _ in tick() }
        .sheet(item: $resultBox) { box in
            FeedbackSheet(result: box.result, teacher: teacher, recorded: model.lastAttemptRecorded, isLastStep: stepIndex >= steps.count - 1,
                          nextStepTitle: steps.indices.contains(stepIndex + 1) ? steps[stepIndex + 1].titleKo : nil,
                          retry: { resultBox = nil; restart() },
                          next: { resultBox = nil; advance() },
                          applyTempo: { q in qpm = q; resultBox = nil; restart() })
                .presentationDetents([.medium, .large])
        }
        .confirmationDialog("지금 손과 팔은 어떤가요?", isPresented: $askComfort, titleVisibility: .visible) {
            Button("편안해요") { evaluate(.comfortable) }
            Button("조금 긴장돼요") { evaluate(.tense) }
            Button("피곤해요") { evaluate(.fatigued) }
            Button("통증이 있어요", role: .destructive) { evaluate(.pain) }
            Button("건너뛰기", role: .cancel) { evaluate(.noResponse) }
        }
    }

    // MARK: Header — exit, where am I, step progress, time

    private var header: some View {
        VStack(spacing: 8) {
            HStack(alignment: .center) {
                Button { model.session?.pause(); model.stopPlayback(); onExit() } label: {
                    Label("나가기", systemImage: "xmark").labelStyle(.iconOnly).font(.title3.weight(.semibold))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("연습 나가기")
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(score.movementKo) · \(phrase.barsKo)").font(.title3.weight(.semibold))
                    HStack(spacing: 6) {
                        if taskCount > 0 { Text("과제 \(taskIndex + 1)/\(taskCount)") }
                        if let t = task, let info = LearningPrinciple.info(for: t, practicedBefore: practicedBefore) {
                            Text("·"); Text(info.name)
                        }
                        if phrase.verificationStatus == .pending { Text("· 검토 대기 악보") }
                    }
                    .font(.subheadline).foregroundStyle(Theme.muted)
                }
                Spacer()
                Button { showTips = true } label: {
                    Label("선생님 팁", systemImage: "lightbulb").font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12).frame(minHeight: 44)
                        .background(Theme.gold.opacity(0.18), in: Capsule())
                }
                .foregroundStyle(Theme.goldInk)
                .accessibilityIdentifier("teacher-tips")
                .popover(isPresented: $showTips, arrowEdge: .top) {
                    TeacherTipView(tip: TeacherCoach.tip(for: phrase, in: score, markings: phraseMarkings)) { showTips = false }
                        .frame(idealWidth: 460, maxWidth: 520)
                        .presentationCompactAdaptation(.sheet)
                }
                if task != nil {
                    Button { showIntro = true } label: { Image(systemName: "info.circle").font(.title3) }
                        .frame(width: 44, height: 44).accessibilityLabel("이 과제 설명 보기")
                }
                Text(timeLabel).font(.headline.monospacedDigit()).foregroundStyle(Theme.muted)
                    .accessibilityLabel("연습 시간 \(timeLabel)")
            }
            if steps.count > 1 { stepPills }
        }
        .padding(.horizontal).padding(.top, 6).padding(.bottom, 8)
    }

    private var stepPills: some View {
        HStack(spacing: 8) {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                Button { jump(to: i) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: doneSteps.contains(i) ? "checkmark.circle.fill" : (i == stepIndex ? "circle.inset.filled" : "circle"))
                        Text("\(i + 1) \(s.titleKo)")
                    }
                    .font(.callout.weight(i == stepIndex ? .semibold : .regular))
                    .padding(.horizontal, 12).frame(minHeight: 36)
                    .background(i == stepIndex ? Theme.forest.opacity(0.16) : Color.clear, in: Capsule())
                    .overlay(Capsule().stroke(Theme.forest.opacity(i == stepIndex ? 0.5 : 0.18)))
                }
                .buttonStyle(.plain)
                .foregroundStyle(doneSteps.contains(i) || i == stepIndex ? Theme.forest : Theme.muted)
                .accessibilityLabel("단계 \(i + 1) \(s.titleKo)" + (doneSteps.contains(i) ? ", 완료" : i == stepIndex ? ", 현재" : ""))
                if i < steps.count - 1 { Rectangle().fill(Theme.forest.opacity(0.2)).frame(width: 14, height: 2) }
            }
            Spacer(minLength: 0)
        }
    }

    private var timeLabel: String {
        let e = Int(now.timeIntervalSince(elapsedStart))
        return budgetSeconds > 0 ? String(format: "%d:%02d / %d분", e / 60, e % 60, budgetSeconds / 60) : String(format: "%d:%02d", e / 60, e % 60)
    }

    /// The printed markings inside this phrase (from the engraving), explained — for the teacher's tips.
    private var phraseMarkings: [String] {
        guard let url = Bundle.main.url(forResource: "marks", withExtension: "json", subdirectory: "Notation/\(score.id)"),
              let d = try? Data(contentsOf: url), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return [] }
        let a = phraseStartQ, b = phraseNotes.map { ($0.onset + $0.duration).double }.max() ?? a
        var out: [(Double, String)] = []
        func add(_ kind: String, _ rows: String) {
            for r in (o[rows] as? [[Any]]) ?? [] {
                guard let t = (r.first as? NSNumber)?.doubleValue, t >= a - 0.01, t < b, r.count > 1, let v = r[1] as? String,
                      let e = MarkingGlossary.explain("\(kind):\(v)") else { continue }
                // a whole-phrase entry ("Si deve suonare…") repeats the phrase at the start of its meaning
                var meaning = e.meaning.replacingOccurrences(of: "\n", with: ", ")
                let head = e.title.lowercased() + " — "
                if meaning.lowercased().hasPrefix(head) { meaning = String(meaning.dropFirst(head.count)) }
                let line = "\(e.title) — \(meaning)"
                if !out.contains(where: { $0.1 == line }) { out.append((t, line)) }
            }
        }
        add("dyn", "dyn"); add("text", "text")
        for r in (o["hairpin"] as? [[Any]]) ?? [] {
            if let t = (r.first as? NSNumber)?.doubleValue, t >= a - 0.01, t < b, r.count > 2, let v = r[2] as? String,
               let e = MarkingGlossary.explain("hairpin:\(v)") { out.append((t, "\(e.name) — \(e.meaning)")) }
        }
        return out.sorted { $0.0 < $1.0 }.map(\.1).prefix(6).map { $0 }
    }

    // MARK: Instruction — one sentence that tells you what to do now

    private var instruction: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: instructionIcon).font(.title2).foregroundStyle(Theme.forest).frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(instructionText).font(.title3.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                if let sub = instructionSub { Text(sub).font(.callout).foregroundStyle(Theme.muted) }
            }
            Spacer()
            if !model.pianoConnected && step?.kind == .play {
                Label("화면 건반 연습 · 기록 안 됨", systemImage: "hand.tap")
                    .font(.caption).padding(.horizontal, 10).padding(.vertical, 6)
                    .foregroundStyle(Theme.goldInk).background(Theme.gold.opacity(0.18), in: Capsule())
                    .accessibilityHint("피아노가 연결되지 않아 화면 건반을 눌러 연습합니다. 진도와 연속 기록에는 반영되지 않습니다")
            }
        }
        .padding(.horizontal).padding(.vertical, 10)
        .frame(minHeight: 64)
    }

    private var instructionIcon: String {
        guard let s = step else { return "music.note" }
        if s.kind == .listen { return demoPlaying ? "speaker.wave.3.fill" : "ear" }
        switch coordinator?.state {
        case .countIn: return "metronome"
        case .playing: return "hand.point.down"
        case .disconnected: return "cable.connector.slash"
        default: return "pianokeys"
        }
    }

    private var instructionText: String {
        guard let s = step else { return "" }
        if s.kind == .listen { return demoPlaying ? "듣는 중…" : (listenedOnce ? "잘 들으셨나요? 다음 단계로 가요." : s.instructionKo) }
        // the hand switch can differ from the step's hand: say what the chosen hand does
        let own = s.hand == hand ? s.instructionKo
            : (hand == .left ? LessonStep.left(mode) : hand == .right ? LessonStep.right(mode) : LessonStep.both(mode)).instructionKo
        guard let c = coordinator else { return own }
        switch c.state {
        case .ready:
            if mode == .tempo || mode == .assessment { return "준비되면 ‘시작’을 누르세요." }
            return own
        case .countIn: return "\(countInBeat)…"
        case .playing:
            if mode == .wait { return "표시된 건반을 누르세요. 천천히 해도 괜찮아요." }
            return mode == .free ? "편하게 쳐 보세요." : "틀려도 멈추지 말고 이어 가세요."
        case .disconnected: return "피아노 연결이 끊겼어요."
        case .paused: return "일시정지"
        case .interrupted: return "중단되었어요. 다시 시작할 수 있어요."
        default: return own
        }
    }

    private var instructionSub: String? {
        guard let s = step else { return nil }
        if s.kind == .listen {
            return demoPlaying ? "악보의 진한 음표와 아래 박자 줄이 지금 나는 소리를 따라가요."
                               : "‘듣기’를 누르면 이 구간을 연주해 드려요. 몇 번이든 다시 들을 수 있어요."
        }
        guard let c = coordinator else { return nil }
        switch c.state {
        case .ready where mode == .wait || mode == .free: return "첫 건반을 누르면 시작해요. 시간 제한은 없어요."
        case .ready: return "\(c.countInBeats)박 세고 시작해요 · \(tempoLabel)"
        case .disconnected: return "이번 시도는 평가하지 않아요. 다시 연결하면 이어 할 수 있어요."
        default: return nil
        }
    }

    // MARK: Keyboard — the main "where do I play" guide

    private var hintLevel: Int {
        guard model.data.settings.showKeyboardGuide else { return 0 }
        return HintPolicy.level(stage: stage, mode: mode, protocolID: task?.protocolID, learned: learned)
    }
    private var keyboardShown: Bool { hintLevel >= 1 || peekKeyboard || !model.pianoConnected }
    private var targetsShown: Bool { hintLevel >= 1 || peekKeyboard }

    private var keyboardRange: ClosedRange<Int> {
        let ps = phraseNotes.map(\.pitch)
        return (ps.min() ?? 48)...(ps.max() ?? 72)
    }

    @ViewBuilder private var keyboardArea: some View {
        VStack(spacing: 6) {
            if keyboardShown {
                HStack {
                    KeyboardLegend(showFeedback: step?.kind == .play && mode == .wait, showFingers: showFingers)
                    if hintLevel <= 1 {
                        Button(peekKeyboard ? "안내 숨기기" : "건반 안내 보기") { peekKeyboard.toggle(); syncAssistance() }
                            .buttonStyle(SecondaryButtonStyle()).font(.callout)
                    }
                }
                PianoKeyboardView(range: keyboardRange,
                                  targets: targetsShown ? guideTargets : [:],
                                  held: Set(model.heldKeys.held.keys),
                                  expected: (step?.kind == .play && mode == .wait && coordinator?.state == .playing) ? expectedNow : nil,
                                  onPress: model.pianoConnected ? nil : { p, on in model.simulate(pitch: p, on: on) })
                    .frame(height: keyboardHeight)
                    .opacity(hintLevel == 1 && !peekKeyboard ? 0.55 : 1)
            } else {
                HStack {
                    Label(HintPolicy.labelKo(hintLevel), systemImage: "brain.head.profile").font(.callout)
                    Spacer()
                    Button("건반 안내 보기") { peekKeyboard = true; syncAssistance() }.buttonStyle(SecondaryButtonStyle())
                }
                .padding(.vertical, 8)
            }
        }
        .padding(.horizontal)
    }

    /// Scales with the screen: ~150pt on iPad mini, up to 230pt on a 13-inch iPad.
    private var keyboardHeight: CGFloat { max(140, min(230, UIScreen.main.bounds.height * 0.17)) }

    /// Next keys: current group (or the first group before starting). In wait mode only the keys still missing.
    private var guideTargets: [Int: KeyTarget] {
        guard step?.kind == .play else { return [:] }
        let ids = !cursorNoteIDs.isEmpty ? cursorNoteIDs : (coordinator?.exercise.groups.first?.noteIDs ?? [])
        let byID = noteByID
        var m: [Int: KeyTarget] = [:]
        for id in ids { if let n = byID[id] { m[n.pitch] = KeyTarget(hand: n.hand, finger: showFingers ? n.finger : nil, printed: n.fingerIsPrinted) } }
        if mode == .wait, let w = coordinator?.wait, !w.isFinished, coordinator?.state == .playing {
            let miss = Set(w.missingPitches)
            m = m.filter { miss.contains($0.key) }
            for p in miss where m[p] == nil { m[p] = KeyTarget(hand: nil, finger: nil) }
        }
        return m
    }

    private var expectedNow: Set<Int> {
        guard let c = coordinator, c.mode == .wait, let w = c.wait, !w.isFinished else { return [] }
        let byID = Dictionary(phraseNotes.map { ($0.id, $0.pitch) }, uniquingKeysWith: { a, _ in a })
        return Set(c.exercise.groups[w.current].noteIDs.compactMap { byID[$0] })
    }

    private var missingIDs: [String] {
        guard let c = coordinator, c.mode == .wait, let w = c.wait, !w.isFinished else { return [] }
        return c.exercise.groups[w.current].noteIDs
    }

    /// Any visible key guide makes the attempt "assisted" (can't count as unaided recall / target-tempo mastery).
    private func syncAssistance() {
        guard let c = model.session, c.mode != .wait else { return }
        c.assistance = targetsShown ? 1 : 0
    }

    // MARK: Bottom bar — listen, one primary action, options

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button { demo() } label: {
                Label(demoPlaying ? "멈춤" : (model.playsOnPiano ? "피아노로 듣기" : "듣기"),
                      systemImage: demoPlaying ? "stop.fill" : (model.playsOnPiano ? "pianokeys" : "speaker.wave.2.fill"))
                    .font(.title3.weight(.semibold)).frame(minWidth: 120, minHeight: 52)
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityHint("이 구간을 선택한 손과 속도로 들려 줍니다")

            HandSwitch(hand: handBinding)

            Spacer(minLength: 8)
            primaryButton
            Spacer(minLength: 8)

            Button { showOptions = true } label: {
                Label("옵션", systemImage: "slider.horizontal.3").font(.body.weight(.medium)).frame(minHeight: 52)
            }
            .buttonStyle(SecondaryButtonStyle())
            .popover(isPresented: $showOptions, arrowEdge: .bottom) { optionsPanel }
        }
        .padding(.horizontal).padding(.vertical, 12)
        .background(.bar)
    }

    @ViewBuilder private var primaryButton: some View {
        if step?.kind == .listen {
            Button { advance() } label: { primaryLabel("다음 단계", "arrow.right") }
                .buttonStyle(PrimaryButtonStyle())
        } else if let c = coordinator {
            switch c.state {
            case .ready where mode == .tempo || mode == .assessment:
                Button { c.startCountIn() } label: { primaryLabel("시작", "play.fill") }
                    .buttonStyle(PrimaryButtonStyle())
            case .playing, .countIn:
                Button { finish() } label: { primaryLabel("다 쳤어요", "checkmark") }
                    .buttonStyle(PrimaryButtonStyle())
            case .disconnected, .interrupted:
                Button { restart() } label: { primaryLabel("다시 시작", "arrow.counterclockwise") }
                    .buttonStyle(PrimaryButtonStyle())
            case .ready:
                Button { advance() } label: { primaryLabel(stepIndex + 1 < steps.count ? "이 단계 건너뛰기" : "다음으로", "forward.end") }
                    .buttonStyle(SecondaryButtonStyle())
            default:
                Button { restart() } label: { primaryLabel("처음부터", "arrow.counterclockwise") }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private func primaryLabel(_ t: String, _ icon: String) -> some View {
        Label(t, systemImage: icon).font(.title3.weight(.semibold)).frame(minWidth: 180, minHeight: 52)
    }

    /// One tap switches hands (the bottom bar); the attempt restarts with the new hand.
    private var handBinding: Binding<HandSelection> {
        Binding(get: { hand }, set: { h in
            guard h != hand else { return }
            hand = h
            restart()
        })
    }

    private var tempoLabel: String { "\(score.beatUnit.labelKo)=\(Int(score.beatUnit.fromQPM(qpm).rounded()))" }

    private var optionsPanel: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("방식", selection: $mode) {
                        ForEach(PracticeMode.allCases, id: \.self) { Text($0.labelKo).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: { Text("연습 방식") } footer: { Text(modeHelp) }
                Section {
                    Stepper(value: $qpm, in: 20...260, step: 4) { Text("속도 \(tempoLabel)").monospacedDigit() }
                } header: { Text("속도") } footer: { Text("느리게 정확히 치는 것이 먼저예요. 두 번 깨끗하게 성공하면 앱이 조금 올리자고 제안해요.") }
                Section {
                    Picker("듣기 소리", selection: $model.data.settings.demoOutput) {
                        Text("자동").tag(DemoOutput.auto); Text("iPad").tag(DemoOutput.appSynth); Text("피아노").tag(DemoOutput.pianoMIDIOut)
                    }
                    .pickerStyle(.segmented)
                } header: { Text("듣기 소리") } footer: { Text("자동: 피아노가 연결되어 있으면 피아노가 직접 연주해요 (전자피아노 음색).") }
                Section {
                    Toggle("건반 안내 보기", isOn: $peekKeyboard)
                } footer: { Text("익숙해진 악구는 안내가 줄어들어요. 켜면 이번 시도는 ‘도움 받음’으로 기록돼요.") }
            }
            .navigationTitle("연습 옵션").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { showOptions = false } } }
        }
        .frame(minWidth: 380, minHeight: 520)
        .onChange(of: mode) { _, _ in restart() }
        .onChange(of: qpm) { _, q in model.session?.qpm = q }
        .onChange(of: peekKeyboard) { _, _ in syncAssistance() }
    }

    private var modeHelp: String {
        switch mode {
        case .wait: return "따라치기: 맞는 건반을 누를 때까지 기다려 줘요. 처음 배울 때 좋아요."
        case .tempo: return "템포: 박자에 맞춰 멈추지 않고 칩니다. 음과 리듬을 함께 평가해요."
        case .free: return "자유: 채점 없이 편하게 칩니다."
        case .assessment: return "평가: 안내 없이 한 번에 쳐서 얼마나 익혔는지 확인해요."
        }
    }

    // MARK: Flow

    private func setup() {
        qpm = task?.qpm ?? model.defaultQPM(for: phrase, score: score)
        steps = LessonStepPlanner.steps(protocolID: task?.protocolID, mode: task?.mode ?? .wait, hand: task?.hand ?? .both,
                                        isNew: task?.isNew ?? !practicedBefore, learned: learned)
        jump(to: 0)
        if task != nil { showIntro = true }
    }

    private func jump(to i: Int) {
        guard steps.indices.contains(i) else { return }
        stepIndex = i
        let s = steps[i]
        hand = s.hand
        mode = s.kind == .listen ? .free : s.mode
        listenedOnce = false
        restart()
    }

    private func advance() {
        doneSteps.insert(stepIndex)
        model.stopPlayback(); demoPlaying = false
        if stepIndex + 1 < steps.count { jump(to: stepIndex + 1) } else { onNext() }
    }

    private func restart() {
        model.stopPlayback(); demoPlaying = false
        _ = model.begin(phrase: phrase, score: score, hand: hand, mode: mode, protocolID: task?.protocolID, qpm: qpm)
        cursorNoteIDs = []
        laneGroup = -1
        syncAssistance()
    }

    private func tick() {
        now = Date()
        defer { syncLane() }
        if demoPlaying, let p = demoPerf, let t = model.playback.elapsed() {
            cursorNoteIDs = p.cursor(at: t)
            return
        }
        guard let c = coordinator else { return }
        c.tick()
        if c.state == .countIn, let a = c.anchor {
            let beatSec = 60.0 / qpm * score.beatUnit.quarters
            let remaining = a - SystemClock().nowSeconds
            let beat = c.countInBeats - Int(remaining / beatSec)
            if beat != countInBeat, beat >= 1 { countInBeat = beat; model.audio.click(accent: beat == 1) }
        }
        guard step?.kind == .play else { return }
        if c.state == .playing, c.mode == .wait, let w = c.wait, !w.isFinished {
            cursorNoteIDs = c.exercise.groups[w.current].noteIDs
        } else if c.state == .playing, let a = c.anchor, c.mode != .wait {
            let pos = (SystemClock().nowSeconds - a) * qpm / 60
            if let g = c.exercise.groups.last(where: { $0.onset.double <= pos }) { cursorNoteIDs = g.noteIDs }
            if let last = c.exercise.groups.last, pos > last.onset.double + 2 { finish() }
        }
        if c.state == .evaluating { finish() }
    }

    private func finish() {
        model.session?.finishPlaying()
        let needsComfort = protocolInfo?.require_comfort_confirmation == true || (score.movement == "III" && mode != .free && mode != .wait)
        if needsComfort { askComfort = true } else { evaluate(nil) }
    }

    private func evaluate(_ comfort: Comfort?) {
        let ex = coordinator?.exercise
        guard let r = model.evaluate(comfort: comfort) else { return }
        if comfort == .pain { model.stopPlayback() }
        if mode == .free && comfort == nil { advance(); return }       // free play is never judged
        if let ex {
            let by = noteByID
            let history = model.data.phraseStates[phrase.id]?.history ?? []
            let soft = score.movement == "I" || phraseNotes.flatMap(\.dynamics).contains { $0 == "p" || $0 == "pp" }
            teacher = TeacherCoach.afterPlay(r, exercise: ex, hand: hand, qpm: qpm, targetQPM: phrase.targetTempo,
                                             previous: Array(history.dropLast()), expectsSoft: soft,
                                             touchInput: !model.pianoConnected,
                                             measureOfGroup: { g in ex.groups.indices.contains(g) ? ex.groups[g].noteIDs.first.flatMap { by[$0]?.measure } : nil })
        } else { teacher = nil }
        resultBox = ResultBox(result: r)
    }

    private func demo() {
        if demoPlaying { model.stopPlayback(); demoPlaying = false; cursorNoteIDs = []; return }
        demoPlaying = true
        let demoHand = step?.kind == .listen ? .both : hand
        demoPerf = model.playDemo(notes: phraseNotes, hand: demoHand, qpm: qpm, movement: score.movement) {
            demoPlaying = false; listenedOnce = true; cursorNoteIDs = []; laneGroup = -1
        }
    }
}

struct ResultBox: Identifiable { let id = UUID(); let result: AttemptResult }

/// Result after an attempt: one headline, a clear number, one good thing / one issue / one next action,
/// and a single obvious way forward.
struct FeedbackSheet: View {
    let result: AttemptResult
    var teacher: TeacherFeedback? = nil
    var recorded: Bool
    var isLastStep: Bool
    var nextStepTitle: String?
    var retry: () -> Void
    var next: () -> Void
    var applyTempo: (Double) -> Void
    @State private var showDetails = false

    private var f1: Double? { result.summary.f1 }
    private var headline: (String, String) {
        guard let f = f1 else { return ("기록했어요", "checkmark.circle") }
        if f >= Thresholds.stableF1 { return ("아주 좋아요!", "star.circle.fill") }
        if f >= 0.85 { return ("거의 다 왔어요", "hand.thumbsup.circle") }
        return ("천천히 한 번 더 해 봐요", "arrow.counterclockwise.circle")
    }

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                Image(systemName: headline.1).font(.system(size: 44)).foregroundStyle(Theme.forest)
                VStack(alignment: .leading, spacing: 4) {
                    Text(headline.0).font(Theme.title(28))
                    if !recorded { Text("화면 건반 연습이라 기록에는 남지 않아요.").font(.callout).foregroundStyle(Theme.muted) }
                }
                Spacer()
                if let f = f1 { ScoreRing(value: f, label: "음 정확도") }
                if let r = result.summary.rhythmInTolerance { ScoreRing(value: r, label: "리듬") }
            }
            if let t = teacher {
                TeacherFeedbackCard(feedback: t)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Label(result.feedback.good, systemImage: "checkmark.seal").font(.body)
                    Label(result.feedback.issue, systemImage: "eye").font(.body)
                    Label(result.feedback.next, systemImage: "arrow.forward.circle").font(.body.weight(.semibold))
                }
            }
            DisclosureGroup("자세히", isExpanded: $showDetails) {
                VStack(alignment: .leading, spacing: 4) { ForEach(result.feedback.details, id: \.self) { Text($0).font(.callout.monospacedDigit()) } }
            }
        }
        .padding(.horizontal, 28).padding(.top, 28).padding(.bottom, 8)
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 12) {
                Button(action: retry) { Label("다시", systemImage: "arrow.counterclockwise").frame(minHeight: 52) }.buttonStyle(SecondaryButtonStyle())
                if case .tempoUp(let q) = result.prescription { Button("조금 빠르게") { applyTempo(q) }.buttonStyle(SecondaryButtonStyle()).frame(minHeight: 52) }
                if case .slowDown(let q, _) = result.prescription { Button("느리게 다시") { applyTempo(q) }.buttonStyle(SecondaryButtonStyle()).frame(minHeight: 52) }
                Spacer()
                Button(action: next) {
                    Label(isLastStep ? "다음 과제" : "다음: \(nextStepTitle ?? "")", systemImage: "arrow.right")
                        .font(.title3.weight(.semibold)).frame(minWidth: 180, minHeight: 52)
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .padding(.horizontal, 28).padding(.vertical, 12)
            .background(.bar)
        }
    }
}

/// The teacher's words after a play-through: one praise, what to fix, how to practise next, where to go.
struct TeacherFeedbackCard: View {
    let feedback: TeacherFeedback
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("선생님 피드백", systemImage: "person.crop.circle.badge.checkmark").font(.headline).foregroundStyle(Theme.forest)
            Label(feedback.praise, systemImage: "checkmark.seal").font(.body)
            VStack(alignment: .leading, spacing: 6) {
                Text("고칠 점").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.muted)
                ForEach(feedback.improve, id: \.self) { Label($0, systemImage: "wrench.adjustable").font(.body).fixedSize(horizontal: false, vertical: true) }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("이렇게 연습해요").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.muted)
                ForEach(Array(feedback.practiceNext.enumerated()), id: \.offset) { i, p in
                    Label(p, systemImage: "\(i + 1).circle").font(.body).fixedSize(horizontal: false, vertical: true)
                }
            }
            Label(feedback.direction, systemImage: "arrow.forward.circle.fill").font(.body.weight(.semibold)).foregroundStyle(Theme.midnight)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.forest.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("teacher-feedback")
    }
}

/// The teacher's tips for the current passage: feel, technique, focus, and the printed markings.
struct TeacherTipView: View {
    let tip: TeacherTip
    var onClose: () -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("선생님 팁", systemImage: "lightbulb.fill").font(.headline).foregroundStyle(Theme.goldInk)
                    Spacer()
                    Button(action: onClose) { Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44) }
                        .foregroundStyle(Theme.midnight).accessibilityLabel("팁 닫기")
                }
                Text(tip.section).font(Theme.title(22))
                section("이런 느낌으로", "heart.text.square", [tip.feel])
                section("테크닉 팁", "hand.raised", tip.technique)
                section("집중할 점", "scope", tip.focus)
                if !tip.markings.isEmpty { section("이 구간의 악보 지시", "music.note.list", tip.markings) }
                Text("악보의 기호를 누르면 각 기호의 뜻도 볼 수 있어요.").font(.footnote).foregroundStyle(Theme.muted)
            }
            .padding(20)
        }
        .accessibilityIdentifier("teacher-tips-panel")
    }
    private func section(_ title: String, _ icon: String, _ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.forest)
            ForEach(lines, id: \.self) { l in
                HStack(alignment: .firstTextBaseline, spacing: 8) { Text("•"); Text(l).fixedSize(horizontal: false, vertical: true) }.font(.body)
            }
        }
    }
}

struct ScoreRing: View {
    let value: Double
    let label: String
    var body: some View {
        ZStack {
            Circle().stroke(Theme.forest.opacity(0.15), lineWidth: 8)
            Circle().trim(from: 0, to: max(0, min(1, value))).stroke(Theme.forest, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(Int((value * 100).rounded()))%").font(.headline.monospacedDigit())
                Text(label).font(.caption.weight(.medium)).foregroundStyle(Theme.muted)
            }
        }
        .frame(width: 92, height: 92)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label) \(Int((value * 100).rounded()))퍼센트")
    }
}

/// Shown before each planned task: what, why (the learning principle), the steps, and the success criterion.
struct TaskIntroCard: View {
    let task: LessonTask
    let protocolInfo: PracticeProtocol?
    let steps: [LessonStep]
    var practiced: Bool
    let phraseLabel: String
    var onListen: () -> Void
    var onStart: () -> Void

    var body: some View {
        let info = LearningPrinciple.info(for: task, practicedBefore: practiced)
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea().onTapGesture(perform: onStart)
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 8) {
                    Text(LearningPrinciple.slotKo(task, practicedBefore: practiced)).font(.callout.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 4).background(Theme.forest.opacity(0.15), in: Capsule())
                    Text(phraseLabel).font(.callout).foregroundStyle(Theme.muted)
                }
                if let info {
                    Text(info.name).font(Theme.title(30))
                    Text(info.why).font(.title3)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("이렇게 진행해요").font(.headline)
                    HStack(spacing: 8) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                            Text("\(i + 1) \(s.titleKo)").font(.callout.weight(.medium))
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(Theme.forest.opacity(0.1), in: Capsule())
                            if i < steps.count - 1 { Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.muted) }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Label("성공 기준: \(LearningPrinciple.successKo(mode: steps.last?.mode ?? task.mode))", systemImage: "target")
                    if let p = protocolInfo {
                        Label("근거: \(LearningPrinciple.gradeKo(p.evidence.grade))", systemImage: "books.vertical").foregroundStyle(Theme.muted)
                    }
                }
                .font(.callout)
                HStack(spacing: 12) {
                    Button(action: onListen) {
                        Label("먼저 듣기", systemImage: "speaker.wave.2.fill").font(.title3.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 56)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    Button(action: onStart) {
                        Text("시작하기").font(.title3.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 56)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(32)
            .frame(maxWidth: 600)
            .cardSurface(24)
            .shadow(radius: 20)
            .padding()
        }
        .accessibilityAddTraits(.isModal)
    }
}

/// Optional on-screen keyboard guide (88 keys window around the phrase). Uses fill + outline + label,
/// never color alone.
struct FreePlayView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    var embeddedSeconds: Int? = nil
    var reason: String = "좋아하는 부분을 채점 없이 자유롭게 연주하세요."
    var taskLabel: String? = nil
    var onDone: (() -> Void)? = nil
    @State private var start = Date()
    @State private var recorded: [MIDIEventRecord] = []

    var body: some View {
        VStack(spacing: 24) {
            if let t = taskLabel { Text(t).font(.subheadline).foregroundStyle(Theme.muted) }
            Text("자유 연주").font(Theme.title(34))
            Text(reason).font(.title3).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            PianoKeyboardView(range: 36...84, held: Set(model.heldKeys.held.keys),
                              onPress: model.pianoConnected ? nil : { p, on in model.simulate(pitch: p, on: on) })
                .frame(height: 150).padding(.horizontal)
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let e = Int(ctx.date.timeIntervalSince(start))
                Text(String(format: "%d:%02d", e / 60, e % 60)).font(.largeTitle.monospacedDigit())
            }
            Button {
                if onDone != nil { onDone?() } else { model.endSession(); dismiss() }
            } label: { Text(onDone != nil ? "다음" : "마치기").font(.title3.weight(.semibold)).frame(minWidth: 200, minHeight: 56) }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(40)
        .onAppear {
            start = Date()
            if model.scores["moonlight_1"] != nil, let p = model.scores["moonlight_1"]?.phrases.first, let s = model.scores["moonlight_1"] {
                _ = model.begin(phrase: p, score: s, hand: .both, mode: .free, protocolID: "P25")   // starts activity clock; free = unscored
            }
        }
    }
}

struct SessionSummaryView: View {
    @EnvironmentObject var model: AppModel
    let plan: LessonPlan
    let started: Date
    var done: (Int?) -> Void
    @State private var rating: Int? = nil

    var body: some View {
        let mins = max(0, Int(Date().timeIntervalSince(started) / 60))
        let doneCount = plan.tasks.filter { $0.state == "done" }.count
        ScrollView {
            VStack(spacing: 22) {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 64)).foregroundStyle(Theme.forest)
                Text(doneCount > 0 ? "수고했어요!" : "다음에 이어서 해요").font(Theme.title(34))
                HStack(spacing: 14) {
                    stat("\(mins)분", "오늘 연습")
                    stat("\(doneCount)/\(plan.tasks.count)", "끝낸 과제")
                    stat("\(model.data.streak.totalPracticeDays)일", "누적 연습일")
                }
                if !model.pianoConnected {
                    Label("피아노 없이 화면 건반으로 한 연습은 진도와 연속 기록에 들어가지 않아요.", systemImage: "info.circle")
                        .font(.callout).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                }
                Text("내일은 오늘 익힌 구간을 힌트 없이 떠올려 보는 것부터 시작해요.").font(.title3).multilineTextAlignment(.center)

                VStack(spacing: 8) {
                    Text("오늘 연습은 즐거웠나요? (선택)").font(.callout).foregroundStyle(Theme.muted)
                    HStack(spacing: 6) {
                        ForEach(1...5, id: \.self) { i in
                            Button { rating = i } label: { Image(systemName: (rating ?? 0) >= i ? "star.fill" : "star").font(.title2) }
                                .frame(width: 48, height: 48).accessibilityLabel("즐거움 \(i)점")
                        }
                    }
                    .foregroundStyle(Theme.goldInk)
                }

                if !model.data.settings.reminder.enabled {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("하루 한 번 알림 받기", systemImage: "bell").font(.headline)
                        Text("정한 시간에 한 번만 알려 드려요. 이미 연습한 날은 알리지 않아요.").font(.callout).foregroundStyle(Theme.muted)
                        Button("알림 켜기") {
                            Task {
                                if await NotificationService.requestPermission() {
                                    model.data.settings.reminder.enabled = true; model.persist()
                                    await NotificationService.reschedule(settings: model.data.settings.reminder, todayMet: model.todayMetMinimum)
                                }
                            }
                        }
                        .buttonStyle(SecondaryButtonStyle()).frame(minHeight: 44)
                    }
                    .padding(18).frame(maxWidth: 520, alignment: .leading)
                    .cardSurface(16)
                }

                Button { done(rating) } label: { Text("완료").font(.title3.weight(.semibold)).frame(minWidth: 240, minHeight: 60) }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .padding(40)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.canvas.ignoresSafeArea())
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.title2.weight(.semibold).monospacedDigit())
            Text(label).font(.caption).foregroundStyle(Theme.muted)
        }
        .frame(minWidth: 110).padding(.vertical, 14)
        .cardSurface(14)
        .accessibilityElement(children: .combine)
    }
}


/// 왼손 · 양손 · 오른손 in one row: always visible, one tap, 44 pt targets, hand colours as in the keyboard legend.
struct HandSwitch: View {
    @Binding var hand: HandSelection
    private let items: [(HandSelection, String, Color)] = [(.left, "왼손", Theme.leftHand), (.both, "양손", Theme.forest), (.right, "오른손", Theme.rightHand)]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.1) { item in
                let on = hand == item.0
                Button { hand = item.0 } label: {
                    Text(item.1)
                        .font(.headline)
                        .foregroundStyle(on ? Color.white : item.2)
                        .frame(minWidth: 58, minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(on ? item.2 : Color.clear))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("hand-\(item.0 == .left ? "left" : item.0 == .right ? "right" : "both")")
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("연습할 손")
    }
}
