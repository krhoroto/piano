import SwiftUI
import UniformTypeIdentifiers
import MoonlightCore

// MARK: 연주 탭 — choose any phrase (no locks), practice directly

struct PlayView: View {
    @EnvironmentObject var model: AppModel
    @State private var movement = "moonlight_1"
    @State private var selected: Phrase?
    @State private var concert: String?

    var body: some View {
        NavigationStack {
            List {
                Picker("악장", selection: $movement) {
                    Text("1악장 · Adagio").tag("moonlight_1"); Text("2악장 · Allegretto").tag("moonlight_2"); Text("3악장 · Presto").tag("moonlight_3")
                }.pickerStyle(.segmented)
                if let s = model.scores[movement] {
                    Section {
                        Button { concert = movement } label: {
                            HStack(spacing: 14) {
                                Image(systemName: model.playsOnPiano ? "pianokeys" : "play.circle").font(.title2).foregroundStyle(Theme.forest)
                                    .frame(width: 44, height: 44).background(Theme.forest.opacity(0.1), in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(model.playsOnPiano ? "피아노로 \(s.movementKo) 감상하기" : "\(s.movementKo) 감상하기").font(.headline).foregroundStyle(Theme.midnight)
                                    Text(model.playsOnPiano ? "연결된 피아노가 사람처럼 연주하고 악보가 따라 넘어가요. 다른 곡은 '감상' 탭에 있어요."
                                                            : "악보가 따라 넘어가며 전곡을 들려줘요. 다른 곡은 '감상' 탭에 있어요.")
                                        .font(.caption).foregroundStyle(Theme.muted)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.muted)
                            }
                            .contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("concert-row")
                    }
                    Section {
                        // Pending phrases stay in order (no confusing gaps such as 5–8 → 13–16) but cannot be opened.
                        ForEach(s.phrases.filter { $0.kind == "music" }) { p in
                            let open = model.data.settings.developerMode || p.isLessonEligible
                            Button { selected = p } label: { PhraseRow(phrase: p, locked: !open) }
                                .frame(minHeight: 44)
                                .disabled(!open)
                                .accessibilityIdentifier(open ? "phrase-row" : "phrase-row-pending")
                        }
                    } header: {
                        Text("연습할 구간을 고르세요").font(.headline).textCase(nil)
                    } footer: {
                        Text("악보: \(s.edition) · \(s.license) · 검증된 마디 \(s.verification.verifiedMeasures)/\(s.verification.totalMeasures). 구간은 2~4마디로 자동으로 나눴어요(교사 검토 전).")
                    }
                }
            }
            .navigationTitle("연주")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionChip() } }
            .fullScreenCover(isPresented: Binding(get: { concert != nil }, set: { if !$0 { concert = nil } })) {
                if let id = concert, let s = model.scores[id] {
                    ListeningView(playback: model.playback, startWith: s.id) { concert = nil }
                }
            }
            .fullScreenCover(item: $selected) { p in
                PracticeView(phrase: p, score: model.score(for: p.id)!, onNext: { selected = nil }, onExit: { model.endSession(); selected = nil })
            }
        }
    }
}

struct PhraseRow: View {
    @EnvironmentObject var model: AppModel
    let phrase: Phrase
    var locked = false
    var body: some View {
        let st = model.data.phraseStates[phrase.id]
        HStack(spacing: 14) {
            Image(systemName: (st?.stage ?? .unlearned) >= .slowStable ? "checkmark.circle.fill" : st == nil ? "circle" : "circle.lefthalf.filled")
                .font(.title3).foregroundStyle(Theme.forest)
            VStack(alignment: .leading, spacing: 3) {
                Text(phrase.barsKo).font(.headline).foregroundStyle(.primary)
                Text(phrase.skillIDs.prefix(3).map { model.skillNames[$0] ?? $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer()
            if locked {
                Label("악보 검토 중", systemImage: "lock").font(.subheadline).foregroundStyle(Theme.muted)
            } else {
                if phrase.verificationStatus == .pending { Label("검토 대기", systemImage: "exclamationmark.circle").font(.caption) }
                if st?.retention == "stale" { Text("오랜만").font(.caption).foregroundStyle(Theme.muted) }
                Text(st?.stage.labelKo ?? "처음").font(.subheadline).foregroundStyle(Theme.muted)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityHint(locked ? "두 판본 악보가 서로 달라 확인 중이라 아직 연습할 수 없어요" : "")
    }
}

// MARK: 성장 탭

struct GrowthView: View {
    @EnvironmentObject var model: AppModel
    @State private var replaying: String?

    private let movements = [("1악장 · 느리게", "moonlight_1"), ("2악장 · 가볍게", "moonlight_2"), ("3악장 · 빠르게", "moonlight_3")]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    weekCard
                    section("악장별 진도", note: "피아노로 힌트 없이 안정적으로 친 구간을 '익힘'으로 셉니다. 악보 검토 중인 구간은 빠져 있어요.") {
                        VStack(spacing: 0) {
                            ForEach(Array(movements.enumerated()), id: \.offset) { i, m in
                                movementRow(m.0, m.1)
                                if i < movements.count - 1 { Divider().padding(.leading, 16) }
                            }
                        }
                        .cardSurface(16)
                    }
                    section("복습 일정", note: "잊을 때쯤 힌트 없이 다시 떠올려 볼 때 가장 오래 기억에 남아요. 1·3·7·14일 간격으로 잡아 드려요.") {
                        let upcoming = Array(model.data.phraseStates.values.filter { $0.reviewDue != nil }
                            .sorted { $0.reviewDue! < $1.reviewDue! }.prefix(12))
                        VStack(spacing: 0) {
                            if upcoming.isEmpty {
                                emptyRow("calendar", "아직 복습할 구간이 없어요", "한 구간을 처음 안정적으로 치면 다음 날 복습이 잡혀요.")
                            }
                            ForEach(Array(upcoming.enumerated()), id: \.element.phraseID) { i, st in
                                let due = st.reviewDue ?? Date()
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(phraseLabel(st.phraseID)).font(.body.weight(.semibold))
                                        Text(st.stage.labelKo).font(.caption).foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                    Text(dueLabel(due)).font(.callout.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(due <= Date() ? Theme.leftHand : Theme.muted)
                                }
                                .padding(.horizontal, 16).padding(.vertical, 12)
                                if i < upcoming.count - 1 { Divider().padding(.leading, 16) }
                            }
                        }
                        .cardSurface(16)
                    }
                    section("내 연주 다시 듣기", note: "피아노로 친 연주를 소리 녹음이 아니라 건반 기록(MIDI)으로 남겨요. 첫날과 지금을 비교해 들어 보세요.") {
                        VStack(spacing: 0) {
                            if model.data.recordings.isEmpty {
                                emptyRow("waveform", "아직 기록이 없어요", "피아노를 연결해 연습하면 여기에 쌓여요.")
                            }
                            let recs = Array(model.data.recordings.suffix(30).reversed())
                            ForEach(Array(recs.enumerated()), id: \.element.id) { i, r in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(r.title).font(.body.weight(.semibold))
                                        Text(r.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                    Button { replay(r) } label: { Image(systemName: replaying == r.id ? "stop.fill" : "play.fill") }
                                        .frame(width: 44, height: 44).accessibilityLabel(replaying == r.id ? "멈춤" : "재생")
                                    ShareLink(item: (try? model.exportRecordingMIDI(r)) ?? URL(fileURLWithPath: "/")) { Image(systemName: "square.and.arrow.up") }
                                        .frame(width: 44, height: 44).accessibilityLabel("MIDI 파일 내보내기")
                                }
                                .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 6)
                                if i < recs.count - 1 { Divider().padding(.leading, 16) }
                            }
                        }
                        .cardSurface(16)
                    }
                }
                .padding(20)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.canvas.ignoresSafeArea())
            .navigationTitle("성장")
        }
    }

    private var weekCard: some View {
        let today = LocalDay.string(Date(), timeZone: .current)
        let secs = (0..<7).map { model.data.streak.logs[LocalDay.add(today, days: -$0)]?.activeSeconds ?? 0 }.reduce(0, +)
        let eligible = movements.flatMap { model.scores[$0.1]?.phrases.filter { $0.kind == "music" && $0.isLessonEligible } ?? [] }
        let learned = eligible.filter { (model.data.phraseStates[$0.id]?.stage ?? .unlearned) >= .slowStable }.count
        let due = model.data.phraseStates.values.filter { ($0.reviewDue ?? .distantFuture) <= Date() }.count
        return section("최근 7일", note: "화면 건반 연습은 빼고, 피아노로 친 시간만 셉니다.") {
            HStack(spacing: 12) {
                statTile("\(Int(secs / 60))분", "피아노 연습")
                statTile("\(learned)", "익힌 구간")
                statTile("\(due)", "오늘 복습")
            }
        }
    }

    private func statTile(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.title2.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.midnight)
            Text(label).font(.footnote).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 16)
        .cardSurface(14)
        .accessibilityElement(children: .combine)
    }

    private func movementRow(_ label: String, _ id: String) -> some View {
        let ps = model.scores[id]?.phrases.filter { $0.kind == "music" && $0.isLessonEligible } ?? []
        let stage = { (p: Phrase) in model.data.phraseStates[p.id]?.stage ?? .unlearned }
        let learned = ps.filter { stage($0) >= .slowStable }.count
        let learning = ps.filter { stage($0) > .unlearned && stage($0) < .slowStable }.count
        let total = max(ps.count, 1)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(label).font(.headline)
                Spacer()
                Text("익힘 \(learned) · 익히는 중 \(learning) · 남음 \(ps.count - learned - learning)")
                    .font(.footnote.monospacedDigit()).foregroundStyle(Theme.muted)
            }
            GeometryReader { g in
                HStack(spacing: 0) {
                    Rectangle().fill(Theme.forest).frame(width: g.size.width * CGFloat(learned) / CGFloat(total))
                    Rectangle().fill(Theme.forest.opacity(0.45)).frame(width: g.size.width * CGFloat(learning) / CGFloat(total))
                    Rectangle().fill(Theme.forest.opacity(0.12))
                }
                .clipShape(Capsule())
            }
            .frame(height: 8)
        }
        .padding(16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): 전체 \(ps.count)구간 중 익힘 \(learned), 익히는 중 \(learning)")
    }

    private func emptyRow(_ symbol: String, _ title: String, _ sub: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.title3).foregroundStyle(Theme.forest)
                .frame(width: 40, height: 40).background(Theme.forest.opacity(0.08), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(sub).font(.callout).foregroundStyle(Theme.muted)
            }
            Spacer()
        }
        .padding(16)
    }

    @ViewBuilder
    private func section<C: View>(_ title: String, note: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.weight(.semibold))
            content()
            Text(note).font(.footnote).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func replay(_ r: Recording) {
        if replaying == r.id { model.audio.stop(); replaying = nil; return }
        replaying = r.id
        let evs = r.events.map { e -> MIDIEventRecord in var x = e; x.origin = .demo; return x }
        model.audio.play(evs) { replaying = nil }
    }
}

// MARK: 라이브러리 탭

extension GrowthView {
    func phraseLabel(_ id: String) -> String {
        guard let ph = model.phrase(id) else { return id }
        let mv = ph.scoreID.hasSuffix("1") ? "1악장" : ph.scoreID.hasSuffix("2") ? "2악장" : "3악장"
        return "\(mv) \(ph.barsKo)"
    }
    func dueLabel(_ d: Date) -> String {
        let cal = Calendar.current
        let n = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: d)).day ?? 0
        return n <= 0 ? "오늘" : n == 1 ? "내일" : "\(n)일 후"
    }
}

struct LibraryView: View {
    @EnvironmentObject var model: AppModel
    @State private var query = ""
    let repertoire: [RepertoireItem] = (try? JSONDecoder().decode(RepertoireFile.self, from: ScoreLibrary.bundledData("repertoire")).pieces) ?? []

    var body: some View {
        NavigationStack {
            List {
                Section("탑재된 곡 (원곡)") {
                    ForEach(["moonlight_1", "moonlight_2", "moonlight_3"], id: \.self) { id in
                        if let s = model.scores[id], matches(s) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Beethoven · Sonata Op.27 No.2 · \(s.movement). \(s.tempoText)").font(.headline)
                                Text("\(s.edition) · \(s.license) · 검증 마디 \(s.verification.verifiedMeasures)/\(s.verification.totalMeasures)").font(.caption)
                                Text(s.attribution).font(.caption2).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                }
                Section {
                    ForEach(model.library.items.filter { !$0.isMoonlight && (query.isEmpty || "\($0.composer) \($0.fullTitle)".localizedCaseInsensitiveContains(query)) }) { it in
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(it.composer) · \(it.fullTitle)").font(.headline)
                            if let e = it.entry {
                                Text([e.source.edition, e.source.encoder, e.source.license].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption)
                                Text(e.verification.summaryKo).font(.caption2).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                } header: {
                    Text("감상 곡 (감상 탭에서 듣기)").textCase(nil)
                } footer: {
                    Text("악보: Mutopia Project (퍼블릭 도메인 / CC BY-SA), 라 캄파넬라: ASAP 데이터셋 (CC BY-NC-SA 4.0). 검증 자료: NIFC 쇼팽 초판본 Humdrum, CCARH 바흐 평균율 Humdrum, ASAP 연주 데이터. iPad 피아노 소리: GeneralUser GS (S. Christian Collins).")
                }
                Section("보조곡·다음 목표 후보 (악보 검증 전 — 레슨에 노출하지 않음)") {
                    ForEach(repertoire.filter { $0.scope != "core" && (query.isEmpty || "\($0.composer) \($0.title) \($0.provisional_skill_ids.joined(separator: " "))".localizedCaseInsensitiveContains(query)) }, id: \.id) { r in
                        HStack { Text("\(r.composer) · \(r.title)"); Spacer(); Text(r.scope == "future" ? "후속 목표" : "보조곡").font(.caption).foregroundStyle(Theme.muted) }
                            .accessibilityHint("검증 전 후보입니다")
                    }
                }
            }
            .searchable(text: $query, prompt: "작곡가, 곡, 기술 검색")
            .navigationTitle("라이브러리")
        }
    }

    private func matches(_ s: ScoreAsset) -> Bool {
        query.isEmpty || "\(s.composer) \(s.work) \(s.movement) \(s.tempoText) \(s.phrases.flatMap(\.skillIDs).joined(separator: " "))".localizedCaseInsensitiveContains(query)
    }
}

struct RepertoireItem: Codable { let id: String; let composer: String; let title: String; let scope: String; let provisional_skill_ids: [String]; let verification_status: String }
struct RepertoireFile: Codable { let pieces: [RepertoireItem] }

// MARK: 설정

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @State private var exporting: URL?
    @State private var importing = false
    @State private var confirmDelete = false
    @State private var importOverwrite = false
    @State private var message: String?

    var body: some View {
        Form {
            Section("연습") {
                Picker("기본 연습 시간", selection: $model.data.settings.dailyMinutes) { Text("5분").tag(5); Text("15분").tag(15); Text("30분").tag(30); Text("60분").tag(60) }
                Toggle("건반 가이드 표시", isOn: $model.data.settings.showKeyboardGuide)
                Toggle("손가락 번호 표시 (악보 운지 + 점선 = 앱 추천)", isOn: $model.data.settings.showEditionFingering)
                Picker("듣기·감상 소리", selection: $model.data.settings.demoOutput) {
                    Text("자동 (피아노 연결 시 피아노)").tag(DemoOutput.auto); Text("iPad 소리").tag(DemoOutput.appSynth)
                    Text("피아노 소리 (MIDI)").tag(DemoOutput.pianoMIDIOut); Text("소리 없이 화면만").tag(DemoOutput.silentVisual)
                }
                Slider(value: $model.data.settings.demoVolume, in: 0...1) { Text("시범 음량") }
                Slider(value: $model.data.settings.metronomeVolume, in: 0...1) { Text("메트로놈 음량") }
            }
            Section("알림 (선택)") {
                Toggle("하루 한 번 알림", isOn: $model.data.settings.reminder.enabled)
                    .onChange(of: model.data.settings.reminder.enabled) { _, on in if on { Task { _ = await NotificationService.requestPermission() } } }
                Stepper("시간: \(model.data.settings.reminder.hour)시", value: $model.data.settings.reminder.hour, in: 0...23)
                Stepper("조용한 시간 시작: \(model.data.settings.reminder.quietStartHour)시", value: $model.data.settings.reminder.quietStartHour, in: 0...23)
                Stepper("조용한 시간 끝: \(model.data.settings.reminder.quietEndHour)시", value: $model.data.settings.reminder.quietEndHour, in: 0...23)
                Toggle("주간 요약", isOn: $model.data.settings.reminder.weeklySummary)
                Toggle("연습 못 한 날 자동 보호(Freeze, 주 2회)", isOn: $model.data.streak.autoFreeze)
            }
            Section("기록") {
                Button("내보내기 (JSON 백업)") { exporting = try? model.exportData() }
                Button("가져오기 (합치기)") { importOverwrite = false; importing = true }
                Button("가져오기 (현재 기록 덮어쓰기)") { importOverwrite = true; importing = true }
                Button("모든 기록 삭제", role: .destructive) { confirmDelete = true }
                if let m = message { Text(m).font(.footnote) }
            }
            Section("개발") {
                Toggle("개발 모드 (검토 대기 악구를 시범용으로 표시)", isOn: $model.data.settings.developerMode)
                NavigationLink("MIDI 진단 (Phase 0)") { DiagnosticsView() }
            }
            Section("출처") {
                Text("악보: Mutopia Project #276, Beethoven Op.27 No.2 (Berners 1908 / A. Winterberger 편집), CC BY-SA 2.5. 앱 내 악보 데이터·렌더링은 이를 변환한 2차 저작물로 같은 조건(CC BY-SA 2.5)을 따릅니다.").font(.footnote)
                Text("악보 렌더링: Verovio (LGPL-3.0), 빌드 시 SVG로 생성. 대조 확인: kernScores Durand 1915 인코딩(앱에 포함하지 않음).").font(.footnote)
            }
        }
        .navigationTitle("설정")
        .onDisappear { model.persist(); model.refreshPlan(); Task { await NotificationService.reschedule(settings: model.data.settings.reminder, todayMet: model.todayMetMinimum) } }
        .sheet(item: Binding(get: { exporting.map(URLBox.init) }, set: { exporting = $0?.url })) { box in ShareLink(item: box.url) { Label("백업 파일 공유/저장", systemImage: "square.and.arrow.up") }.padding() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { r in
            do { try model.importData(from: try r.get(), overwrite: importOverwrite); message = "가져오기 완료" } catch { message = "가져오기 실패: \(error.localizedDescription)" }
        }
        .confirmationDialog("모든 연습 기록을 삭제할까요? 되돌릴 수 없습니다. 먼저 내보내기를 권합니다.", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("삭제", role: .destructive) { model.deleteAllData() }
        }
    }
}

struct URLBox: Identifiable { let url: URL; var id: String { url.path } }

// MARK: 최초 실행

struct OnboardingView: View {
    @EnvironmentObject var model: AppModel
    @State private var step = 0
    @State private var soundPlaying = false
    private let total = 4

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                ForEach(0..<total, id: \.self) { i in
                    Capsule().fill(i <= step ? Theme.forest : Theme.forest.opacity(0.15)).frame(width: i == step ? 28 : 10, height: 8)
                }
            }
            .padding(.top, 24)
            .accessibilityElement().accessibilityLabel("\(total)단계 중 \(step + 1)단계")
            Spacer(minLength: 16)
            Group {
                switch step {
                case 0: welcome
                case 1: soundCheck
                case 2: connect
                default: goal
                }
            }
            .frame(maxWidth: 640)
            .padding(.horizontal, 32)
            Spacer(minLength: 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.canvas.ignoresSafeArea())
        .animation(.easeInOut(duration: 0.2), value: step)
    }

    private var welcome: some View {
        VStack(spacing: 20) {
            Image(systemName: "moon.stars.fill").font(.system(size: 64)).foregroundStyle(Theme.gold).accessibilityHidden(true)
            Text("Moonlight").font(Theme.title(44))
            Text("월광 소나타를 하루 15분씩, 끝까지 칠 수 있게 도와 드려요.").font(.title3).multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 12) {
                Label("먼저 듣고, 한 손씩, 그다음 양손으로", systemImage: "ear")
                Label("아래 건반에 칠 곳이 색으로 표시돼요 (왼손 L · 오른손 R)", systemImage: "pianokeys")
                Label("잊을 때쯤 다시 꺼내 보는 복습 일정을 앱이 짜 드려요", systemImage: "calendar")
            }
            .font(.body)
            .padding(20).cardSurface(16)
            primary("시작하기") { step = 1 }
        }
    }

    private var soundCheck: some View {
        VStack(spacing: 20) {
            Image(systemName: "speaker.wave.2.fill").font(.system(size: 56)).foregroundStyle(Theme.forest).accessibilityHidden(true)
            Text("소리 확인").font(Theme.title(32))
            Text("‘듣기’를 누르면 앱이 연주를 들려 드려요. 소리가 들리는지 확인해 주세요.").font(.title3).multilineTextAlignment(.center)
            Button {
                soundPlaying = true
                if let s = model.scores["moonlight_1"], let p = s.phrases.first {
                    model.playDemo(notes: Array(s.notes(for: p).prefix(12)), hand: .right, qpm: 100) { soundPlaying = false }
                }
            } label: {
                Label(soundPlaying ? "재생 중…" : "듣기", systemImage: "speaker.wave.2.fill").font(.title2.weight(.semibold)).frame(minWidth: 220, minHeight: 64)
            }
            .buttonStyle(SecondaryButtonStyle())
            Text("안 들리면 iPad 볼륨을 올려 보세요. 무음 스위치와 상관없이 재생돼요.").font(.callout).foregroundStyle(Theme.muted)
            primary("잘 들려요") { step = 2 }
        }
    }

    private var connect: some View {
        VStack(spacing: 18) {
            Image(systemName: model.pianoConnected ? "checkmark.circle.fill" : "cable.connector").font(.system(size: 56))
                .foregroundStyle(model.pianoConnected ? Theme.correct : Theme.forest)
            Text(model.pianoConnected ? "피아노가 연결됐어요" : "피아노 연결").font(Theme.title(32))
            if model.pianoConnected {
                Text("건반 입력이 확인됐어요. 이제 앱이 연주를 듣고 알려 줄 수 있어요.").font(.title3).multilineTextAlignment(.center)
            } else {
                ConnectionGuide()
                Text("연결한 뒤 피아노 건반 하나를 눌러 보세요. 자동으로 확인돼요.").font(.callout.weight(.semibold))
                Text("상태: \(model.connection.userLabelKo)").font(.callout).foregroundStyle(Theme.muted)
            }
            PianoKeyboardView(range: 48...72, held: Set(model.heldKeys.held.keys)).frame(height: 90)
            if model.pianoConnected {
                primary("다음") { step = 3 }
            } else {
                primary("피아노 없이 먼저 둘러보기") { step = 3 }
                Text("케이블이 없어도 화면 건반으로 연습 흐름을 해 볼 수 있어요. 이때는 기록에 남지 않아요.")
                    .font(.footnote).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            }
        }
    }

    private var goal: some View {
        VStack(spacing: 20) {
            Image(systemName: "flag.checkered").font(.system(size: 56)).foregroundStyle(Theme.forest)
            Text("하루 15분이면 충분해요").font(Theme.title(32))
            Text("익숙한 1악장으로 가볍게 시작하고, 2악장과 3악장의 짧은 부분을 섞어서 연습해요. 시간은 홈 화면에서 언제든 바꿀 수 있어요.")
                .font(.title3).multilineTextAlignment(.center)
            primary("첫 레슨 보러 가기") {
                model.data.onboardingDone = true; model.data.settings.dailyMinutes = 15; model.persist(); model.refreshPlan()
            }
        }
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).font(.title3.weight(.semibold)).frame(minWidth: 280, minHeight: 60) }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 8)
    }
}

struct ConnectionGuide: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("YDP-164 뒷면 USB TO HOST 단자 ↔ USB 2.0 A-B 케이블 (3m 미만, USB 3.0 케이블은 사용 불가)", systemImage: "cable.connector")
            Label("USB-C iPad: A-B 케이블 + 호환 USB-C 어댑터/허브 (USB-C↔B 단일 케이블은 실물 확인 후 권장)", systemImage: "ipad.landscape")
            Label("Lightning iPad: Lightning-USB 3 카메라 어댑터(충전 단자 있는 것)", systemImage: "bolt")
            Label("헤드폰은 피아노에 직접 연결하세요. 앱은 내 연주를 다시 소리 내지 않습니다.", systemImage: "headphones")
            Text("Smart Pianist 앱은 필요 없습니다. 연결 문제의 원인이 앱으로 모두 해결된다고 보장할 수는 없어요.").font(.footnote).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: 640, alignment: .leading)
    }
}

// MARK: Phase 0 MIDI diagnostics

struct DiagnosticsView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        List {
            Section("상태") {
                Text(model.connection.userLabelKo)
                if model.connection.needsUserChoice {
                    ForEach(model.connection.sources, id: \.uniqueID) { s in Button("이 기기 사용: \(s.name)") { model.chooseDevice(s) } }
                }
                Button("다시 검색") { model.midi.rescan() }
            }
            Section("MIDI 소스") {
                ForEach(model.connection.sources, id: \.uniqueID) { s in
                    HStack { Text(s.name); Spacer(); Text(model.connection.connected.contains(s.uniqueID) ? "연결됨" : "대기").font(.caption) }
                }
                if model.connection.sources.isEmpty { Text("감지된 소스 없음").foregroundStyle(Theme.muted) }
            }
            Section("페달 (CC 값, 실물 지원 여부 미확인)") {
                Text("CC64 서스테인 \(model.heldKeys.pedal[64] ?? 0) · CC66 소스테누토 \(model.heldKeys.pedal[66] ?? 0) · CC67 소프트 \(model.heldKeys.pedal[67] ?? 0)").monospacedDigit()
                Text("눌린 건반: \(model.heldKeys.held.keys.sorted().map(String.init).joined(separator: " "))").monospacedDigit()
            }
            Section("최근 이벤트") {
                ForEach(Array(model.lastEvents.reversed().enumerated()), id: \.offset) { _, e in
                    Text("[\(e.origin.rawValue)] \(e.type.rawValue) ch\(e.channel + 1) \(e.pitch.map { "note \($0)" } ?? "") \(e.velocity.map { "vel \($0)" } ?? "") \(e.controller.map { "cc\($0)=\(e.value ?? 0)" } ?? "")")
                        .font(.caption.monospaced())
                }
            }
            Section("오디오 출력 경로") {
                ForEach(model.audio.route().outputs, id: \.self) { Text($0) }
                Text(model.audio.route().isBuiltInSpeaker ? "iPad 스피커: 시범음은 기본적으로 꺼져 있습니다 (갑작스러운 소리 방지)." : "외부 출력 감지됨").font(.footnote)
            }
            Section("가상 MIDI (실물 없이 테스트 — 진도/Streak에 반영 안 됨)") {
                HStack { ForEach([60, 62, 64, 65, 67], id: \.self) { p in Button("\(p)") { model.simulate(pitch: p, on: true); DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { model.simulate(pitch: p, on: false) } }.buttonStyle(SecondaryButtonStyle()) } }
            }
            Section("연결 안내") { ConnectionGuide() }
        }
        .navigationTitle("MIDI 진단")
    }
}
