import SwiftUI
import UniformTypeIdentifiers
import MoonlightCore

/// 감상: a small concert library. Pick a piece or movement on the left, the connected piano (or the iPad)
/// plays it with human shaping in the chosen style, and the score turns by itself. Movements and pieces
/// of a collection can follow one another automatically. Tap any marking on the score to see what it means.
struct ListeningView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var playback: PlaybackEngine
    var startWith: String? = nil
    var onClose: (() -> Void)? = nil

    @AppStorage("listen.style") private var styleID = "score"
    @AppStorage("listen.autoAdvance") private var autoAdvance = true
    /// 전곡 자동 재생: after the collection's last piece, go on to the next collection (whole library)
    @AppStorage("listen.wholeLibrary") private var wholeLibrary = false
    @AppStorage("listen.lastItem") private var lastItem = "moonlight_1"
    @State private var current: ListenItem?
    @State private var music: PlayableMusic?
    @State private var perf: Performance?
    @State private var handOf: [String: Hand] = [:]
    @State private var hand: HandSelection = .both
    @State private var speed = 1.0
    @State private var position = 0.0
    @State private var cursor: [String] = []
    @State private var scrubbing = false
    @State private var marking: String?
    @State private var showInfo = false
    @State private var showListSheet = false
    @State private var sidebar = true
    @State private var importing = false
    @State private var importError: String?
    @State private var scoreLoading = true
    @State private var playToken = 0          // ignores finish callbacks of replaced performances
    private let timer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    private var style: InterpretationStyle { InterpretationStyle.named(styleID) }
    private func nextItem(_ id: String) -> ListenItem? { library.next(after: id, wholeLibrary: wholeLibrary) }
    private func previousItem(_ id: String) -> ListenItem? { library.previous(before: id, wholeLibrary: wholeLibrary) }
    private var library: ListeningLibrary { model.library }

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 900
            HStack(spacing: 0) {
                if wide && sidebar {
                    LibraryList(library: library, current: current?.id, playing: playback.isPlaying,
                                onImport: { importing = true }, onRemove: remove) { select($0, play: true) }
                        .frame(width: min(340, geo.size.width * 0.3))
                    Divider()
                }
                VStack(spacing: 0) {
                    header(wide: wide)
                    Divider().opacity(0.4)
                    scoreArea
                    transport(wide: wide)
                }
            }
        }
        .background(Theme.canvas.ignoresSafeArea())
        .onAppear {
            if current == nil { select(library.item(startWith ?? lastItem) ?? library.items.first, play: false) }
            bindRemote()
        }
        .onDisappear { model.stopPlayback(); NowPlaying.shared.clear() }
        .onChange(of: playback.isPlaying) { _, _ in publishNowPlaying() }
        .onReceive(timer) { _ in
            guard !scrubbing, let p = perf, let t = playback.elapsed() else { return }
            position = t
            cursor = p.cursor(at: t)
        }
        .onChange(of: hand) { _, _ in rerender(keepPlace: true) }
        .onChange(of: speed) { _, _ in rerender(keepPlace: true) }
        .onChange(of: styleID) { _, _ in rerender(keepPlace: true) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.midi, UTType(filenameExtension: "mid") ?? .midi], allowsMultipleSelection: true) { r in
            guard case .success(let urls) = r else { return }
            var last: URL?
            for u in urls {
                do { last = try ImportedMIDI.add(u) } catch { importError = "‘\(u.lastPathComponent)’을(를) 읽지 못했어요. 표준 MIDI 파일(.mid)인지 확인해 주세요." }
            }
            model.reloadLibrary()
            if let last, let item = library.items.first(where: { $0.fileURL?.lastPathComponent == last.lastPathComponent }) { select(item, play: false) }
        }
        .alert("가져오기 실패", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("확인", role: .cancel) { importError = nil }
        } message: { Text(importError ?? "") }
        .sheet(isPresented: $showInfo) { if let c = current { PieceInfoSheet(item: c, style: style) } }
        .sheet(isPresented: $showListSheet) {
            NavigationStack {
                LibraryList(library: library, current: current?.id, playing: playback.isPlaying,
                            onImport: { showListSheet = false; importing = true }, onRemove: remove) { select($0, play: true); showListSheet = false }
                    .navigationTitle("곡 목록").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("닫기") { showListSheet = false } } }
            }
        }
    }

    // MARK: header — piece, style, sound

    private func header(wide: Bool) -> some View {
        HStack(spacing: 10) {
            if let onClose {
                Button { model.stopPlayback(); onClose() } label: {
                    Image(systemName: "xmark").font(.title3.weight(.semibold)).frame(width: 44, height: 44)
                }
                .accessibilityLabel("감상 닫기")
            }
            Button { if wide { withAnimation { sidebar.toggle() } } else { showListSheet = true } } label: {
                Image(systemName: wide ? "sidebar.left" : "music.note.list").font(.title3).frame(width: 44, height: 44)
            }
            .accessibilityLabel(wide ? (sidebar ? "곡 목록 숨기기" : "곡 목록 보기") : "곡 목록")
            .accessibilityIdentifier("library-toggle")
            VStack(alignment: .leading, spacing: 2) {
                Text(current?.fullTitle ?? "곡을 고르세요").font(.title3.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                Text(subtitle).font(.subheadline).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 8)
            Button { showInfo = true } label: { Image(systemName: "info.circle").font(.title3).frame(width: 44, height: 44) }
                .accessibilityLabel("곡 정보와 악보 출처").disabled(current == nil)
            styleMenu
            soundMenu
        }
        .padding(.horizontal).padding(.vertical, 6)
    }

    private var subtitle: String {
        guard let c = current else { return "" }
        var s = c.composer
        if c.isImported { return "내 파일 · 파일에 기록된 연주 그대로 · " + routeText }
        if style.id != "score" { s += " · \(style.name) — 실제 녹음이 아닌 특징 근사" }
        else { s += " · " + routeText }
        return s
    }

    private var styleMenu: some View {
        Menu {
            let composer = current?.composer ?? ""
            Section("이 곡에 어울리는 스타일") {
                ForEach(InterpretationStyle.all.filter { $0.id == "score" || $0.suits.contains(composer) }) { s in styleButton(s) }
            }
            Section("다른 스타일") {
                ForEach(InterpretationStyle.all.filter { $0.id != "score" && !$0.suits.contains(composer) }) { s in styleButton(s) }
            }
            Section { Text(InterpretationStyle.disclaimer) }
        } label: {
            Label(style.id == "score" ? "연주 스타일" : style.name.replacingOccurrences(of: " (근사)", with: ""), systemImage: "person.wave.2")
                .font(.subheadline.weight(.semibold)).padding(.horizontal, 12).frame(minHeight: 44)
                .background(Theme.forest.opacity(0.1), in: Capsule())
        }
        .accessibilityIdentifier("style-menu")
        .disabled(current?.isImported ?? false)
    }

    private func styleButton(_ s: InterpretationStyle) -> some View {
        Button { styleID = s.id } label: {
            if s.id == styleID { Label(s.name, systemImage: "checkmark") } else { Text(s.name) }
            Text(s.traits)
        }
    }

    private var soundMenu: some View {
        Menu {
            Picker("소리", selection: $model.data.settings.demoOutput) {
                Text("자동 (피아노 연결 시 피아노)").tag(DemoOutput.auto)
                Text("iPad 소리").tag(DemoOutput.appSynth)
                Text("피아노 소리").tag(DemoOutput.pianoMIDIOut)
            }
        } label: {
            Image(systemName: model.playsOnPiano ? "pianokeys" : "ipad").font(.title3).frame(width: 44, height: 44)
        }
        .accessibilityLabel(model.playsOnPiano ? "소리: 피아노" : "소리: iPad")
        .onChange(of: model.data.settings.demoOutput) { _, _ in model.persist(); rerender(keepPlace: true) }
    }

    private var routeText: String {
        if model.playsOnPiano { return "연결된 피아노가 연주해요" }
        return model.pianoConnected ? "iPad로 들려줘요" : "피아노를 연결하면 피아노 소리로 들려요"
    }

    // MARK: score

    private var scoreArea: some View {
        ZStack(alignment: .bottom) {
            if let c = current, c.isImported {
                if let p = perf { PianoRollView(performance: p, position: position).padding(12) }
            } else if let c = current {
                ScoreWebView(movement: c.id, cursor: cursor.map { (id: $0, hand: handOf[$0]) }, follow: !scrubbing,
                             onTapMarking: { k in withAnimation(.easeOut(duration: 0.2)) { marking = k } }, tappedMarking: marking,
                             onLoading: { done in scoreLoading = !done })
                    .padding(.horizontal, 8)
                    .accessibilityLabel("악보 \(c.fullTitle)")
            } else {
                Text("왼쪽 목록에서 곡을 고르세요").foregroundStyle(Theme.muted).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if let c = current, !c.isImported, scoreLoading {
                ProgressView("악보 불러오는 중…").controlSize(.large).tint(Theme.forest)
                    .foregroundStyle(Theme.muted).frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
            }
            if let k = marking {
                MarkingCard(key: k) { withAnimation { marking = nil } }
            } else if !playback.isPlaying && !(current?.isImported ?? false) {
                TapHint().padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Capsule().fill(Theme.surface).shadow(color: .black.opacity(0.12), radius: 6, y: 2))
                    .overlay(Capsule().stroke(Theme.muted.opacity(0.25)))
                    .padding(.bottom, 10)
            }
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: transport

    private func transport(wide: Bool) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Text(barText).font(.callout.monospacedDigit().weight(.semibold)).foregroundStyle(Theme.midnight).frame(minWidth: 64, alignment: .leading)
                Text(timeText(position)).font(.callout.monospacedDigit()).foregroundStyle(Theme.muted)
                Slider(value: $position, in: 0...max(1, perf?.duration ?? 1), onEditingChanged: { editing in
                    scrubbing = editing
                    if !editing {
                        if playback.isPlaying { start(from: position) } else if let p = perf { cursor = p.cursor(at: position) }
                    }
                })
                .tint(Theme.forest)
                .accessibilityLabel("재생 위치")
                .accessibilityValue(barText)
                Text(timeText(perf?.duration ?? 0)).font(.callout.monospacedDigit()).foregroundStyle(Theme.muted)
            }
            HStack(spacing: 12) {
                Button { step(-1) } label: { Image(systemName: "backward.end.fill").font(.title3).frame(width: 52, height: 52) }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityLabel(position > 3 ? "처음으로" : "이전 곡")
                Button { playback.isPlaying ? pause() : start(from: position) } label: {
                    Label(playback.isPlaying ? "일시정지" : "재생", systemImage: playback.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title3.weight(.semibold)).frame(minWidth: wide ? 170 : 130, minHeight: 52)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(current == nil)
                Button { step(1) } label: { Image(systemName: "forward.end.fill").font(.title3).frame(width: 52, height: 52) }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(current.flatMap { nextItem($0.id) } == nil)
                    .accessibilityLabel("다음 곡")
                Spacer(minLength: 4)
                Menu {
                    Picker("자동 재생", selection: advanceMode) {
                        Text("끄기 (이 곡만)").tag(0)
                        Text("같은 묶음 다음 곡").tag(1)
                        Text("전곡 자동 재생 (라이브러리 전체)").tag(2)
                    }
                } label: {
                    Label(advanceText(wide: wide), systemImage: advanceMode.wrappedValue == 2 ? "infinity" : advanceMode.wrappedValue == 1 ? "arrow.right.to.line" : "1.circle")
                        .font(.subheadline.weight(.semibold)).frame(minHeight: 52)
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("auto-advance")
                .accessibilityLabel("자동 재생: \(advanceText(wide: true))")
                Menu {
                    Picker("연주할 손", selection: $hand) {
                        Text("양손 모두").tag(HandSelection.both)
                        Text("왼손만 (오른손은 내가)").tag(HandSelection.left)
                        Text("오른손만 (왼손은 내가)").tag(HandSelection.right)
                    }
                    Picker("빠르기", selection: $speed) {
                        ForEach([0.6, 0.7, 0.8, 0.9, 1.0, 1.1], id: \.self) { Text("\(Int($0 * 100))%").tag($0) }
                    }
                } label: {
                    Label("\(handText) · \(Int(speed * 100))%", systemImage: "slider.horizontal.3").frame(minHeight: 52)
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityLabel("연주할 손과 빠르기")
            }
        }
        .padding(.horizontal).padding(.vertical, 10)
        .background(.bar)
    }

    /// 0 off, 1 the collection, 2 the whole library
    private var advanceMode: Binding<Int> {
        Binding(get: { !autoAdvance ? 0 : wholeLibrary ? 2 : 1 },
                set: { autoAdvance = $0 > 0; wholeLibrary = $0 == 2; publishNowPlaying() })
    }
    private func advanceText(wide: Bool) -> String {
        switch advanceMode.wrappedValue {
        case 0: return wide ? "자동 재생 끔" : "한 곡"
        case 2: return wide ? "전곡 자동 재생" : "전곡"
        default: return wide ? "묶음 자동 재생" : "묶음"
        }
    }
    private var barText: String { perf?.bar(at: position).map { "\($0)마디" } ?? "–" }
    private var handText: String { hand == .both ? "양손" : hand == .left ? "왼손만" : "오른손만" }
    private func timeText(_ s: Double) -> String { String(format: "%d:%02d", Int(s) / 60, Int(s) % 60) }

    // MARK: actions

    private func select(_ item: ListenItem?, play: Bool) {
        guard let item else { return }
        model.stopPlayback()
        playToken += 1
        current = item; lastItem = item.id
        marking = nil; position = 0; cursor = []
        music = ListeningLibrary.music(for: item, scores: model.scores)
        var m: [String: Hand] = [:]
        for n in music?.notes ?? [] { if let h = n.hand { m[n.id] = h } }
        handOf = m
        rerender(keepPlace: false)
        if play { start(from: 0) } else { publishNowPlaying() }
    }

    private func rerender(keepPlace: Bool) {
        let wasPlaying = playback.isPlaying
        let t = playback.elapsed() ?? position
        let ratio = (perf?.duration ?? 0) > 0 ? t / perf!.duration : 0
        if wasPlaying { model.stopPlayback() }
        if let url = current?.fileURL {
            perf = (try? Data(contentsOf: url)).flatMap { try? MIDIFileReader.performance($0, speed: speed, hand: hand).0 }
            var hm: [String: Hand] = [:]
            for n in perf?.notes ?? [] { if let h = n.hand { hm[n.noteID] = h } }
            handOf = hm
        } else {
            guard let m = music else { perf = nil; return }
            perf = ExpressiveRenderer.render(m, style: style, hand: hand, speed: speed)
        }
        if keepPlace, let p = perf {
            position = min(p.duration, ratio * p.duration)
            if wasPlaying { start(from: position) }
        }
    }

    private func start(from: Double) {
        guard let p = perf else { return }
        let from = from >= p.duration - 0.5 ? 0 : from
        playToken += 1
        let token = playToken
        model.play(p, from: from) {
            guard token == playToken else { return }
            position = 0; cursor = []
            if autoAdvance, let c = current, let n = nextItem(c.id) { select(n, play: true) } else { publishNowPlaying() }
        }
        publishNowPlaying(elapsed: from)
    }

    // MARK: lock screen / Control Center

    private func bindRemote() {
        let np = NowPlaying.shared
        np.onPlay = { if !playback.isPlaying { start(from: position) } }
        np.onPause = { if playback.isPlaying { pause() } }
        np.onNext = { step(1) }
        np.onPrevious = { step(-1) }
        np.onSeek = { t in
            position = t
            if playback.isPlaying { start(from: t) } else { if let p = perf { cursor = p.cursor(at: t) }; publishNowPlaying() }
        }
    }

    private func publishNowPlaying(elapsed: Double? = nil) {
        guard let c = current else { NowPlaying.shared.clear(); return }
        NowPlaying.shared.update(title: c.fullTitle, artist: c.composer, album: c.collection,
                                 duration: perf?.duration ?? 0, elapsed: elapsed ?? playback.elapsed() ?? position,
                                 playing: playback.isPlaying, hasNext: nextItem(c.id) != nil)
    }

    private func remove(_ item: ListenItem) {
        guard let url = item.fileURL else { return }
        if current?.id == item.id { model.stopPlayback(); current = nil; perf = nil }
        ImportedMIDI.remove(url)
        model.reloadLibrary()
    }

    private func pause() {
        position = playback.elapsed() ?? position
        playToken += 1
        model.stopPlayback()
    }

    private func step(_ dir: Int) {
        guard let c = current else { return }
        if dir < 0 {
            if position > 3 || previousItem(c.id) == nil {
                position = 0; cursor = []
                if playback.isPlaying { start(from: 0) }
            } else {
                select(previousItem(c.id), play: playback.isPlaying)
            }
        } else if let n = nextItem(c.id) {
            select(n, play: playback.isPlaying)
        }
    }
}

/// The library browser: collections by composer, each piece with its length and verification.
struct LibraryList: View {
    let library: ListeningLibrary
    let current: String?
    let playing: Bool
    var onImport: () -> Void = {}
    var onRemove: (ListenItem) -> Void = { _ in }
    var onSelect: (ListenItem) -> Void
    @State private var query = ""

    /// 60+ pieces: a search over title, composer and collection ("녹턴", "쇼팽", "Clair") filters the list.
    private func matches(_ item: ListenItem) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return true }
        let hay = [item.title, item.fullTitle, item.composer, item.collection, item.entry?.titleEn ?? ""].joined(separator: " ")
        return q.split(separator: " ").allSatisfy { hay.localizedCaseInsensitiveContains($0) }
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                        TextField("곡 찾기 (예: 녹턴, 쇼팽, 달빛)", text: $query)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .accessibilityIdentifier("library-search")
                        if !query.isEmpty {
                            Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted) }
                                .buttonStyle(.plain).accessibilityLabel("검색어 지우기")
                        }
                    }
                    .frame(minHeight: 44)
                }
                if query.isEmpty {
                Section {
                    ForEach(library.collections.first(where: { $0.id == "내 파일" })?.items ?? []) { item in
                        Button { onSelect(item) } label: { row(item) }
                            .listRowBackground(item.id == current ? Theme.forest.opacity(0.12) : Theme.surface)
                            .id(item.id)
                            .swipeActions { Button(role: .destructive) { onRemove(item) } label: { Label("삭제", systemImage: "trash") } }
                    }
                    Button(action: onImport) { Label("MIDI 파일 가져오기", systemImage: "square.and.arrow.down") .frame(minHeight: 44) }
                        .accessibilityIdentifier("import-midi")
                } header: {
                    Text("내 파일").font(.headline).foregroundStyle(Theme.midnight).textCase(nil)
                } footer: {
                    Text("저작권이 있는 곡(영화·애니메이션 음악 등)은 앱에 넣을 수 없어요. 직접 구한 MIDI 파일을 가져오면 이 iPad에만 저장되고, 파일에 기록된 연주 그대로 재생돼요.")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
                }
                ForEach(library.collections.filter { c in c.items.contains(where: matches) && (c.id != "내 파일" || !query.isEmpty) }) { c in
                    Section {
                        ForEach(c.items.filter(matches)) { item in
                            Button { onSelect(item) } label: { row(item) }
                                .listRowBackground(item.id == current ? Theme.forest.opacity(0.12) : Theme.surface)
                                .id(item.id)
                                .accessibilityIdentifier("listen-\(item.id)")
                        }
                    } header: {
                        Text(c.id).font(.headline).foregroundStyle(Theme.midnight).textCase(nil)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .onAppear { if let c = current { proxy.scrollTo(c, anchor: .center) } }
        }
    }

    private func row(_ item: ListenItem) -> some View {
        HStack(spacing: 10) {
            Image(systemName: item.id == current ? (playing ? "speaker.wave.2.fill" : "music.note") : "music.note")
                .foregroundStyle(item.id == current ? Theme.forest : Theme.muted).frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.body.weight(item.id == current ? .semibold : .regular)).foregroundStyle(Theme.midnight)
                    .multilineTextAlignment(.leading)
                Text(meta(item)).font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func meta(_ item: ListenItem) -> String {
        if item.isImported { return "MIDI 파일 · 피아노 롤로 표시" }
        var parts: [String] = []
        if let d = item.durationHint { parts.append(String(format: "약 %d분", max(1, Int((d / 60).rounded())))) }
        if let v = item.entry?.verification {
            parts.append(v.notesConfirmed.map { "검증 \(String(format: "%.1f", $0 * 100))%" } ?? "단일 출처")
        } else if item.isMoonlight { parts.append("3개 판본 대조") }
        return parts.joined(separator: " · ")
    }
}

/// Piece information: character, edition and licence (credits required by CC BY-SA), verification, style.
struct PieceInfoSheet: View {
    let item: ListenItem
    let style: InterpretationStyle
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let e = item.entry, !e.character.isEmpty { Section("곡 소개") { Text(e.character) } }
                Section("악보") {
                    if let e = item.entry {
                        LabeledContent("판본", value: e.source.edition.isEmpty ? "—" : e.source.edition)
                        LabeledContent("입력", value: e.source.encoder.isEmpty ? "—" : e.source.encoder)
                        LabeledContent("라이선스", value: e.source.license.isEmpty ? "—" : e.source.license)
                        if !e.source.mutopiaId.isEmpty { LabeledContent("출처", value: "Mutopia Project \(e.source.mutopiaId)") }
                        Text(e.verification.summaryKo).font(.callout)
                    } else if item.isImported {
                        Text("직접 가져온 MIDI 파일이에요. 이 iPad에만 저장되고, 파일에 기록된 빠르기·셈여림·페달 그대로 재생돼요. 악보는 없어서 피아노 롤로 보여 줘요.").font(.callout)
                    } else {
                        Text("Mutopia Project 판본을 kern(Durand)·DCML 자료와 마디마다 대조해 검증했어요. 라이브러리 탭에서 자세한 출처를 볼 수 있어요.").font(.callout)
                    }
                    Text("조판: LilyPond. 악보의 기호를 누르면 뜻과 연주법이 나와요.").font(.caption).foregroundStyle(Theme.muted)
                }
                Section("연주 스타일 · \(style.name)") {
                    Text(style.traits)
                    Text(InterpretationStyle.disclaimer).font(.caption).foregroundStyle(Theme.muted)
                }
            }
            .navigationTitle(item.fullTitle).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("닫기") { dismiss() } } }
        }
    }
}
