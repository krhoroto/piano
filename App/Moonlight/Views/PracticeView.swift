import SwiftUI
import WebKit
import MoonlightCore

/// Runs a daily plan task by task. Tab bar is hidden (full-screen cover).
struct LessonRunnerView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State var plan: LessonPlan
    @State private var index = 0
    @State private var started = Date()
    @State private var finished = false
    @State private var askedNotifications = false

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
                    FreePlayView(embeddedSeconds: task.seconds, reason: task.reason) { next() }
                } else if let p = model.phrase(task.phraseID!), let s = model.score(for: p.id) {
                    PracticeView(phrase: p, score: s, task: task, header: "과제 \(index + 1)/\(plan.tasks.count)",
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

struct PracticeView: View {
    @EnvironmentObject var model: AppModel
    let phrase: Phrase
    let score: ScoreAsset
    var task: LessonTask? = nil
    var header = ""
    var budgetSeconds = 0
    var elapsedStart = Date()
    var onNext: () -> Void = {}
    var onExit: () -> Void = {}

    @State private var mode: PracticeMode = .wait
    @State private var hand: HandSelection = .right
    @State private var qpm: Double = 72
    @State private var resultBox: ResultBox?
    @State private var showIntro = false
    @State private var peekHint = false
    @State private var showDetails = false
    @State private var askComfort = false
    @State private var demoPlaying = false
    @State private var cursorNoteIDs: [String] = []
    @State private var now = Date()
    @State private var countInBeat = 0
    private let timer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    var coordinator: PracticeSessionCoordinator? { model.session }
    var protocolInfo: PracticeProtocol? { task.flatMap { t in model.protocols.first { $0.id == t.protocolID } } }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScoreWebView(movement: score.id, phraseID: phrase.id, highlight: cursorNoteIDs, missing: missingIDs)
                .frame(maxHeight: .infinity)
                .layoutPriority(1)
                .accessibilityLabel("악보 \(phrase.measureRangeLabel)")
            hintBar
            if guideVisible {
                HandLegend().padding(.horizontal).padding(.top, 4)
                KeyboardGuideView(targets: guideTargets, held: Set(model.heldKeys.held.keys))
                    .frame(height: 120).padding(.horizontal)
                    .opacity(hintLevel == 1 && !peekHint ? 0.45 : 1)
            }
            hintLine
            controls
        }
        .background(Theme.ivory.opacity(0.3))
        .overlay { if showIntro, let t = task { TaskIntroCard(task: t, protocolInfo: protocolInfo, hintLevel: hintLevel, phraseLabel: "월광 \(score.movement) · \(phrase.measureRangeLabel)", practiced: practicedBefore, onListen: { showIntro = false; demo() }) { showIntro = false } } }
        .onAppear(perform: setup)
        .onReceive(timer) { _ in tick() }
        .sheet(item: $resultBox) { box in
            FeedbackSheet(result: box.result, showDetails: $showDetails,
                          retry: { resultBox = nil; restart() },
                          next: { resultBox = nil; onNext() },
                          applyTempo: { q in qpm = q; resultBox = nil; restart() })
                .presentationDetents([.medium])
        }
        .confirmationDialog("지금 손과 팔은 어떤가요?", isPresented: $askComfort, titleVisibility: .visible) {
            Button("편안해요") { evaluate(.comfortable) }
            Button("조금 긴장돼요") { evaluate(.tense) }
            Button("피곤해요") { evaluate(.fatigued) }
            Button("통증이 있어요", role: .destructive) { evaluate(.pain) }
            Button("건너뛰기", role: .cancel) { evaluate(.noResponse) }
        }
    }

    private var missingIDs: [String] {
        guard let c = coordinator, c.mode == .wait, let w = c.wait, !w.isFinished else { return [] }
        return c.exercise.groups[w.current].noteIDs
    }

    private var topBar: some View {
        HStack {
            Button { model.session?.pause(); onExit() } label: { Label("마치기", systemImage: "xmark") }.frame(minWidth: 56, minHeight: 44)
            Spacer()
            VStack(spacing: 2) {
                Text("월광 \(score.movement) · \(phrase.measureRangeLabel) \(header.isEmpty ? "" : "· \(header)")").font(.headline)
                HStack(spacing: 6) {
                    if phrase.verificationStatus == .pending { Text("검토 대기 악보").font(.caption).padding(.horizontal, 6).background(Theme.gold.opacity(0.3), in: Capsule()) }
                    if phrase.fingeringStatus == "edition_unreviewed" && model.data.settings.showEditionFingering {
                        Text("운지: 1908 판본(전문가 검토 전)").font(.caption).foregroundStyle(.secondary)
                    }
                    Text("원곡").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(timeLabel).monospacedDigit().font(.headline).frame(minWidth: 110, alignment: .trailing)
                .accessibilityLabel("연습 시간 \(timeLabel)")
        }
        .padding(.horizontal).padding(.vertical, 8)
    }

    private var timeLabel: String {
        let e = Int(now.timeIntervalSince(elapsedStart))
        let b = budgetSeconds
        return b > 0 ? String(format: "%d:%02d / %d:%02d", e / 60, e % 60, b / 60, b % 60) : String(format: "%d:%02d", e / 60, e % 60)
    }

    private var hintLine: some View {
        HStack {
            if let c = coordinator {
                switch c.state {
                case .ready: Text(mode == .wait || mode == .free ? "첫 건반을 누르면 시작합니다." : "준비되면 ‘시작’을 누르세요. \(c.countInBeats)박 카운트인 후 시작합니다.")
                case .countIn: Text("카운트인 \(countInBeat)…").font(.title2.monospacedDigit())
                case .playing: Text(protocolInfo?.steps.first?.action ?? (mode == .wait ? "맞는 건반을 누르면 다음으로 넘어갑니다. 시간 제한은 없어요." : "틀려도 멈추지 말고 이어가세요."))
                case .disconnected: Label("피아노 연결이 끊겼습니다. 이번 시도는 평가하지 않아요. 다시 연결되면 이어갈 수 있습니다.", systemImage: "cable.connector.slash")
                case .paused: Text("일시정지")
                case .interrupted: Text("중단되었습니다. 다시 시작할 수 있어요.")
                default: Text(" ")
                }
            }
            Spacer()
            if let t = task, let info = LearningPrinciple.info(for: t, practicedBefore: practicedBefore) {
                Button { showIntro = true } label: { Label(info.name, systemImage: "lightbulb") }
                    .buttonStyle(.bordered).font(.callout)
                    .accessibilityHint("이 과제를 하는 이유와 방법을 다시 봅니다")
            }
        }
        .padding(.horizontal).frame(minHeight: 44)
    }

    /// One row in landscape; two rows when the iPad is portrait so nothing is pushed off-screen.
    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { listenButton; modePicker; handPicker; Spacer(minLength: 8); tempoStepper; resetButton; primaryButton }
            VStack(spacing: 10) {
                HStack(spacing: 12) { listenButton; modePicker; handPicker }
                HStack(spacing: 12) { tempoStepper; Spacer(minLength: 8); resetButton; primaryButton }
            }
        }
        .padding()
    }

    private var listenButton: some View {
        Button { demo() } label: {
            Label(demoPlaying ? "정지" : "듣기", systemImage: demoPlaying ? "stop.fill" : "speaker.wave.2.fill")
                .font(.title3.weight(.semibold)).fixedSize().frame(minWidth: 96, minHeight: 44)
        }
            .buttonStyle(.borderedProminent).tint(Theme.gold)
            .accessibilityHint("선택한 손과 속도로 MIDI 시범을 재생합니다")
    }
    private var modePicker: some View {
        Picker("모드", selection: $mode) { ForEach(PracticeMode.allCases, id: \.self) { Text($0.labelKo).tag($0) } }
            .pickerStyle(.segmented).frame(minWidth: 300, maxWidth: 380)
            .onChange(of: mode) { _, _ in restart() }
    }
    private var handPicker: some View {
        Picker("손", selection: $hand) { Text("오른손").tag(HandSelection.right); Text("왼손").tag(HandSelection.left); Text("양손").tag(HandSelection.both) }
            .pickerStyle(.segmented).frame(minWidth: 200, maxWidth: 240)
            .onChange(of: hand) { _, _ in restart() }
    }
    private var tempoStepper: some View {
        Stepper(value: $qpm, in: 20...260, step: 2) {
            Text("\(score.beatUnit.labelKo)=\(Int(score.beatUnit.fromQPM(qpm).rounded()))").monospacedDigit().lineLimit(1).fixedSize()
        }
        .fixedSize()
        .onChange(of: qpm) { _, q in model.session?.qpm = q }
        .accessibilityLabel("속도")
    }
    private var resetButton: some View {
        Button { restart() } label: { Image(systemName: "arrow.counterclockwise") }.frame(width: 56, height: 56).buttonStyle(.bordered)
            .accessibilityLabel("다시")
    }

    @ViewBuilder private var primaryButton: some View {
        if let c = coordinator {
            switch c.state {
            case .ready where mode == .tempo || mode == .assessment:
                Button("시작") { c.startCountIn() }.buttonStyle(.borderedProminent).frame(minWidth: 96, minHeight: 56)
            case .playing, .countIn:
                Button("완료") { finish() }.buttonStyle(.borderedProminent).frame(minWidth: 96, minHeight: 56)
            case .disconnected, .interrupted:
                Button("다시 시작") { restart() }.buttonStyle(.borderedProminent).frame(minWidth: 96, minHeight: 56)
            default:
                Button("건너뛰기") { onNext() }.buttonStyle(.bordered).fixedSize().frame(minWidth: 96, minHeight: 56)
            }
        }
    }

    /// Keys to show on the guide: the current group (or the first group before starting), each with its hand.
    /// In wait mode only the keys still missing are shown.
    private var guideTargets: [Int: Hand?] {
        let ids = !cursorNoteIDs.isEmpty ? cursorNoteIDs : (coordinator?.exercise.groups.first?.noteIDs ?? [])
        let notes = score.notes(for: phrase)
        var m: [Int: Hand?] = [:]
        for id in ids { if let n = notes.first(where: { $0.id == id }) { m[n.pitch] = n.hand } }
        if mode == .wait, let w = coordinator?.wait, !w.isFinished, coordinator?.state == .playing {
            let miss = Set(w.missingPitches)
            m = m.filter { miss.contains($0.key) }
            for p in miss where m[p] == nil { m[p] = .some(nil) }
        }
        return m
    }

    private var practicedBefore: Bool { model.data.phraseStates[phrase.id] != nil }
    private var stage: MasteryStage { model.data.phraseStates[phrase.id]?.stage ?? .unlearned }
    /// P20 fading: 2 = guide on, 1 = hidden but can be peeked, 0 = none. The settings switch can turn the guide off entirely.
    private var hintLevel: Int {
        guard model.data.settings.showKeyboardGuide else { return 0 }
        return HintPolicy.level(stage: stage, mode: mode, protocolID: task?.protocolID,
                                learned: model.data.phraseStates[phrase.id]?.firstStableDate != nil)
    }
    private var guideVisible: Bool { hintLevel >= 1 || peekHint }
    /// Any visible guide makes the attempt "assisted", so it can't count as unaided recall or target-tempo mastery.
    private func syncAssistance() { model.session?.assistance = guideVisible ? 1 : 0 }

    private var hintBar: some View {
        HStack(spacing: 10) {
            Image(systemName: ["brain.head.profile", "eye.trianglebadge.exclamationmark", "pianokeys"][hintLevel]).foregroundStyle(Theme.forest)
            Text(HintPolicy.labelKo(hintLevel)).font(.callout)
            if hintLevel <= 1 {
                Button(peekHint ? "건반 숨기기" : "건반 보기") { peekHint.toggle(); if peekHint { syncAssistance() } }
                    .buttonStyle(.bordered)
                    .accessibilityHint("건반 안내를 봅니다. 이번 시도는 힌트 사용으로 기록됩니다")
                if peekHint { Text("이번 시도는 힌트 사용으로 기록").font(.caption).foregroundStyle(.secondary) }
            }
            Spacer()
        }
        .padding(.horizontal).padding(.top, 6)
    }

    private func setup() {
        mode = task?.mode ?? .wait
        hand = task?.hand ?? .right
        qpm = task?.qpm ?? model.defaultQPM(for: phrase, score: score)
        restart()
        if task != nil { showIntro = true }
    }

    private func restart() {
        model.audio.stop(); demoPlaying = false
        _ = model.begin(phrase: phrase, score: score, hand: hand, mode: mode, protocolID: task?.protocolID, qpm: qpm)
        cursorNoteIDs = []
        peekHint = false
        syncAssistance()
    }

    private func tick() {
        now = Date()
        guard let c = coordinator else { return }
        c.tick()
        if c.state == .countIn, let a = c.anchor {
            let beatSec = 60.0 / qpm * score.beatUnit.quarters
            let remaining = a - SystemClock().nowSeconds
            let beat = c.countInBeats - Int(remaining / beatSec)
            if beat != countInBeat, beat >= 1 { countInBeat = beat; model.audio.click(accent: beat == 1) }
        }
        if c.state == .playing, c.mode == .wait, let w = c.wait, !w.isFinished {
            cursorNoteIDs = c.exercise.groups[w.current].noteIDs
        } else if c.state == .playing, let a = c.anchor, c.mode != .wait {
            let pos = (SystemClock().nowSeconds - a) * qpm / 60
            if let g = c.exercise.groups.last(where: { $0.onset.double <= pos }) { cursorNoteIDs = g.noteIDs }
            if let last = c.exercise.groups.last, pos > last.onset.double + 2 { finish() }   // auto end of range
        }
        if c.state == .evaluating { finish() }
    }

    private func finish() {
        model.session?.finishPlaying()
        // safety question only for fast / repeated material (P06/P07 or mvt III), one tap
        let needsComfort = protocolInfo?.require_comfort_confirmation == true || (score.movement == "III" && mode != .free)
        if needsComfort { askComfort = true } else { evaluate(nil) }
    }

    private func evaluate(_ comfort: Comfort?) {
        guard let r = model.evaluate(comfort: comfort) else { return }
        resultBox = ResultBox(result: r)
        if comfort == .pain { model.audio.stop() }
    }

    private func demo() {
        if demoPlaying { model.audio.stop(); demoPlaying = false; return }
        demoPlaying = true
        model.playDemo(notes: score.notes(for: phrase), hand: hand, qpm: qpm) { demoPlaying = false }
    }
}

struct ResultBox: Identifiable { let id = UUID(); let result: AttemptResult }

struct FeedbackSheet: View {
    let result: AttemptResult
    @Binding var showDetails: Bool
    var retry: () -> Void
    var next: () -> Void
    var applyTempo: (Double) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(result.feedback.good, systemImage: "checkmark.seal").font(.title3)
            Label(result.feedback.issue, systemImage: "eye").font(.body)
            Label(result.feedback.next, systemImage: "arrow.forward.circle").font(.body.weight(.semibold))
            DisclosureGroup("자세히", isExpanded: $showDetails) {
                VStack(alignment: .leading, spacing: 4) { ForEach(result.feedback.details, id: \.self) { Text($0).font(.callout.monospacedDigit()) } }
            }
            HStack {
                Button("다시", action: retry).buttonStyle(.bordered).frame(minHeight: 56)
                if case .tempoUp(let q) = result.prescription { Button("속도 올려서 다시") { applyTempo(q) }.buttonStyle(.bordered).frame(minHeight: 56) }
                if case .slowDown(let q, _) = result.prescription { Button("느리게 다시") { applyTempo(q) }.buttonStyle(.bordered).frame(minHeight: 56) }
                Spacer()
                Button("다음 과제", action: next).buttonStyle(.borderedProminent).frame(minHeight: 56)
            }
        }
        .padding(24)
    }
}

/// Fixed notation for the phrase: pre-rendered Verovio SVG (bundled, offline). The cursor is moved
/// by our stable noteIDs through a tiny local script. No network access is ever made.
struct ScoreWebView: UIViewRepresentable {
    let movement: String
    let phraseID: String
    var highlight: [String]
    var missing: [String]

    final class Coordinator {
        var loaded: String?
        var idmap: [String: [String]] = [:]           // our noteID -> verovio element ids
    }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .nonPersistent()
        let v = WKWebView(frame: .zero, configuration: cfg)
        v.isOpaque = false; v.backgroundColor = .clear
        v.scrollView.isScrollEnabled = true
        return v
    }

    func updateUIView(_ v: WKWebView, context: Context) {
        let c = context.coordinator
        if c.loaded != phraseID {
            c.loaded = phraseID
            guard let dir = Bundle.main.url(forResource: movement, withExtension: nil, subdirectory: "Notation"),
                  let svg = try? String(contentsOf: dir.appendingPathComponent("\(phraseID).svg")) else {
                v.loadHTMLString("<p style='font:17px -apple-system'>이 구간의 악보 이미지가 없습니다.</p>", baseURL: nil); return
            }
            if c.idmap.isEmpty, let d = try? Data(contentsOf: dir.appendingPathComponent("idmap.json")),
               let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let m = obj["verovioToNoteIDs"] as? [String: [String]] {
                for (vid, ids) in m { for id in ids { c.idmap[id, default: []].append(vid) } }
            }
            let html = """
            <html><head><meta name='viewport' content='width=device-width, initial-scale=1'>
            <style>body{margin:0;background:transparent} svg{width:100%;height:auto}
            .cur use,.cur path{fill:#C1A36D!important}
            .miss use{fill:#365B55!important}
            @media (prefers-color-scheme: dark){ svg{filter:invert(0.92)} }</style></head>
            <body>\(svg)<script>
            function mark(cls, ids){document.querySelectorAll('.'+cls).forEach(e=>e.classList.remove(cls));
              ids.forEach(i=>{const e=document.getElementById(i); if(e){e.classList.add(cls);}});}
            </script></body></html>
            """
            v.loadHTMLString(html, baseURL: nil)
        }
        let cur = highlight.flatMap { c.idmap[$0] ?? [] }
        let miss = missing.flatMap { c.idmap[$0] ?? [] }
        let js = "if(window.mark){mark('cur',\(json(cur)));mark('miss',\(json(miss)));}"
        v.evaluateJavaScript(js, completionHandler: nil)
    }

    private func json(_ a: [String]) -> String { "[" + a.map { "\"\($0)\"" }.joined(separator: ",") + "]" }
}

/// Optional on-screen keyboard guide (88 keys window around the phrase). Uses fill + outline + label,
/// never color alone.
struct KeyboardGuideView: View {
    /// pitch -> hand (nil = hand not marked in the edition)
    var targets: [Int: Hand?]
    var held: Set<Int>

    private func color(_ p: Int) -> Color? {
        guard let h = targets[p] else { return nil }
        switch h { case .some(.R): return Theme.rightHand; case .some(.L): return Theme.leftHand; default: return Theme.gold }
    }
    private func tag(_ p: Int) -> String? {
        guard let h = targets[p] else { return nil }
        switch h { case .some(.R): return "R"; case .some(.L): return "L"; default: return "•" }
    }

    var body: some View {
        GeometryReader { geo in
            let keys = Array(targets.keys)
            let lo = max(21, (keys.min() ?? 60) - 12), hi = min(108, max(lo + 24, (keys.max() ?? 72) + 12))
            let whites = (lo...hi).filter { ![1, 3, 6, 8, 10].contains($0 % 12) }
            let w = geo.size.width / CGFloat(max(whites.count, 1))
            ZStack(alignment: .topLeading) {
                HStack(spacing: 0) {
                    ForEach(whites, id: \.self) { p in
                        Rectangle().fill(color(p) ?? (held.contains(p) ? Theme.muted.opacity(0.35) : .white))
                            .overlay(Rectangle().stroke(.black.opacity(0.4)))
                            .overlay(alignment: .bottom) {
                                if let t = tag(p) { Text(t).font(.title3.weight(.heavy)).foregroundStyle(.white).padding(.bottom, 6) }
                                else if p % 12 == 0 { Text("C\(p / 12 - 1)").font(.system(size: 9)).foregroundStyle(.secondary).padding(.bottom, 2) }
                            }
                            .overlay(alignment: .top) { if held.contains(p) { Circle().fill(Theme.midnight).frame(width: 8, height: 8).padding(.top, 4) } }
                            .frame(width: w)
                    }
                }
                ForEach(Array((lo...hi).filter { [1, 3, 6, 8, 10].contains($0 % 12) }), id: \.self) { p in
                    let idx = whites.filter { $0 < p }.count
                    Rectangle().fill(color(p) ?? .black)
                        .overlay(alignment: .bottom) { if let t = tag(p) { Text(t).font(.callout.weight(.heavy)).foregroundStyle(.white).padding(.bottom, 4) } }
                        .overlay(alignment: .top) { if held.contains(p) { Circle().fill(.white).frame(width: 7, height: 7).padding(.top, 4) } }
                        .frame(width: w * 0.6, height: geo.size.height * 0.6)
                        .offset(x: CGFloat(idx) * w - w * 0.3)
                }
            }
        }
        .accessibilityLabel("건반 가이드: 오른손 \(targets.values.filter { $0 == .R }.count)개, 왼손 \(targets.values.filter { $0 == .L }.count)개")
    }
}

/// Small legend so the colours are never the only cue.
struct HandLegend: View {
    var body: some View {
        HStack(spacing: 16) {
            Label { Text("왼손 L").fontWeight(.semibold) } icon: { RoundedRectangle(cornerRadius: 3).fill(Theme.leftHand).frame(width: 18, height: 18) }
            Label { Text("오른손 R").fontWeight(.semibold) } icon: { RoundedRectangle(cornerRadius: 3).fill(Theme.rightHand).frame(width: 18, height: 18) }
            Label { Text("노랑: 판본에 손 표시 없음") } icon: { Circle().fill(Theme.gold).frame(width: 12, height: 12) }
            Spacer()
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
}

/// Free play: never scored; recorded (hardware only) and counted as real practice time.
struct FreePlayView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    var embeddedSeconds: Int? = nil
    var reason: String = "좋아하는 부분을 채점 없이 자유롭게 연주하세요."
    var onDone: (() -> Void)? = nil
    @State private var start = Date()
    @State private var recorded: [MIDIEventRecord] = []

    var body: some View {
        VStack(spacing: 24) {
            Text("자유 연주").font(Theme.title(30))
            Text(reason).foregroundStyle(.secondary)
            KeyboardGuideView(targets: [:], held: Set(model.heldKeys.held.keys)).frame(height: 110).padding(.horizontal)
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let e = Int(ctx.date.timeIntervalSince(start))
                Text(String(format: "%d:%02d", e / 60, e % 60)).font(.largeTitle.monospacedDigit())
            }
            Button("마치기") {
                if onDone != nil { onDone?() } else { model.endSession(); dismiss() }
            }
            .buttonStyle(.borderedProminent).frame(minWidth: 160, minHeight: 56)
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
        VStack(spacing: 18) {
            Text("오늘 연습을 마쳤어요").font(Theme.title(30))
            let mins = Int(Date().timeIntervalSince(started) / 60)
            Text("\(mins)분 · 누적 연습일 \(model.data.streak.totalPracticeDays + 1)일").foregroundStyle(.secondary)
            let newly = plan.tasks.compactMap(\.phraseID).filter { (model.data.phraseStates[$0]?.stage ?? .unlearned) >= .slowStable }
            if !newly.isEmpty { Text("느린 안정 이상 악구: \(newly.count)개").font(.headline) }
            Text("다음 목표: 내일 첫 과제는 오늘 익힌 악구를 힌트 없이 확인하는 것으로 시작해요.").multilineTextAlignment(.center)
            HStack { ForEach(1...5, id: \.self) { i in Button { rating = i } label: { Image(systemName: (rating ?? 0) >= i ? "star.fill" : "star") }.frame(width: 44, height: 44).accessibilityLabel("즐거움 \(i)점") } }
            Text("즐거움 평가 (선택)").font(.caption).foregroundStyle(.secondary)
            Button("완료") { done(rating) }.buttonStyle(.borderedProminent).frame(minWidth: 160, minHeight: 56)
        }
        .padding(40)
        .overlay(alignment: .bottom) {
            // notification permission: asked only after a lesson, with context first (spec §3.2)
            if !model.data.settings.reminder.enabled {
                VStack(spacing: 8) {
                    Text("매일 정한 시간에 한 번만 알려 드릴까요? 이미 연습한 날은 알리지 않아요.").font(.callout)
                    Button("알림 켜기") {
                        Task {
                            if await NotificationService.requestPermission() {
                                model.data.settings.reminder.enabled = true; model.persist()
                                await NotificationService.reschedule(settings: model.data.settings.reminder, todayMet: model.todayMetMinimum)
                            }
                        }
                    }.buttonStyle(.bordered).frame(minHeight: 44)
                }.padding()
            }
        }
    }
}

/// Shown before each planned task: what, why (the learning principle), how, and what counts as success.
struct TaskIntroCard: View {
    let task: LessonTask
    let protocolInfo: PracticeProtocol?
    let hintLevel: Int
    let phraseLabel: String
    var practiced: Bool = false
    var onListen: (() -> Void)? = nil
    var onStart: () -> Void

    var body: some View {
        let info = LearningPrinciple.info(for: task, practicedBefore: practiced)
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(LearningPrinciple.slotKo(task, practicedBefore: practiced)).font(.callout.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Theme.forest.opacity(0.15), in: Capsule())
                    Text(phraseLabel).font(.callout).foregroundStyle(.secondary)
                }
                if let info {
                    Text(info.name).font(Theme.title(28))
                    Label(info.why, systemImage: "lightbulb").font(.body)
                }
                if !task.reason.isEmpty { Text(task.reason).font(.callout).foregroundStyle(.secondary) }
                if let p = protocolInfo, !p.steps.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("방법").font(.headline)
                        ForEach(Array(p.steps.enumerated()), id: \.offset) { i, st in
                            Text("\(i + 1). \(st.action)").font(.body)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Label("성공 기준: \(LearningPrinciple.successKo(mode: task.mode))", systemImage: "target")
                    Label(HintPolicy.labelKo(hintLevel), systemImage: "eye")
                    if let p = protocolInfo {
                        Label("근거: \(LearningPrinciple.gradeKo(p.evidence.grade)) (\(p.evidence.grade))", systemImage: "books.vertical")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.callout)
                HStack(spacing: 12) {
                    if let onListen {
                        Button(action: onListen) { Label("먼저 듣기", systemImage: "speaker.wave.2.fill").font(.title3.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 56) }
                            .buttonStyle(.borderedProminent).tint(Theme.gold)
                    }
                    Button(action: onStart) { Text("시작").font(.title3.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 56) }
                        .buttonStyle(.borderedProminent).tint(Theme.forest)
                }
            }
            .padding(28)
            .frame(maxWidth: 560)
            .background(.background, in: RoundedRectangle(cornerRadius: 20))
            .padding()
        }
        .accessibilityAddTraits(.isModal)
    }
}
