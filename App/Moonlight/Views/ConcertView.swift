import SwiftUI
import MoonlightCore

/// 감상: the whole movement played by the connected piano (its own sound, via MIDI) or the iPad,
/// while the score turns by itself and shows where the music is.
/// You can let the app play one hand and play the other yourself (반주).
struct ConcertView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var playback: PlaybackEngine
    let score: ScoreAsset
    var onClose: () -> Void

    @State private var hand: HandSelection = .both
    @State private var speed = 1.0
    @State private var perf: Performance?
    @State private var position = 0.0          // seconds, kept while paused
    @State private var cursor: [String] = []
    @State private var scrubbing = false
    private let timer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    private var qpm: Double { PerformanceBuilder.concertQPM(score.movement) * speed }
    private var handOf: [String: Hand?] { Dictionary(score.notes.map { ($0.id, $0.hand) }, uniquingKeysWith: { a, _ in a }) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.4)
            ScoreWebView(movement: score.id, cursor: cursor.map { (id: $0, hand: handOf[$0] ?? nil) }, follow: !scrubbing)
                .padding(.horizontal, 8)
                .frame(maxHeight: .infinity)
            transport
        }
        .background(Theme.canvas.ignoresSafeArea())
        .onAppear { rebuild() }
        .onDisappear { model.stopPlayback() }
        .onReceive(timer) { _ in
            guard !scrubbing, let p = perf, let t = playback.elapsed() else { return }
            position = t
            cursor = p.cursor(at: t)
        }
        .onChange(of: hand) { _, _ in restartKeepingPlace() }
        .onChange(of: speed) { _, _ in restartKeepingPlace() }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { model.stopPlayback(); onClose() } label: {
                Image(systemName: "xmark").font(.title3.weight(.semibold)).frame(width: 44, height: 44)
            }
            .accessibilityLabel("감상 닫기")
            VStack(alignment: .leading, spacing: 2) {
                Text("감상 · \(score.movementKo) \(score.tempoText)").font(.title3.weight(.semibold))
                Text(routeText).font(.subheadline).foregroundStyle(Theme.muted)
            }
            Spacer()
            Menu {
                Picker("소리", selection: $model.data.settings.demoOutput) {
                    Text("자동 (피아노 연결 시 피아노)").tag(DemoOutput.auto)
                    Text("iPad 소리").tag(DemoOutput.appSynth)
                    Text("피아노 소리").tag(DemoOutput.pianoMIDIOut)
                }
            } label: {
                Label(model.playsOnPiano ? "피아노 소리" : "iPad 소리", systemImage: model.playsOnPiano ? "pianokeys" : "ipad")
                    .font(.subheadline.weight(.semibold)).padding(.horizontal, 12).frame(minHeight: 44)
                    .background(Theme.forest.opacity(0.1), in: Capsule())
            }
            .onChange(of: model.data.settings.demoOutput) { _, _ in model.persist(); restartKeepingPlace() }
        }
        .padding(.horizontal).padding(.vertical, 6)
    }

    private var routeText: String {
        if model.playsOnPiano { return "연결된 피아노가 직접 연주해요 · 페달 \(pedalText)" }
        return model.pianoConnected ? "iPad로 들려줘요" : "피아노를 연결하면 피아노 소리로 들을 수 있어요"
    }
    private var pedalText: String {
        switch perf?.pedalSource { case "edition": return "악보대로"; case "auto (bass changes)": return "베이스 바뀔 때 자동"; default: return "없음" }
    }

    private var transport: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Text(timeText(position)).font(.callout.monospacedDigit()).foregroundStyle(Theme.muted)
                Slider(value: $position, in: 0...max(1, perf?.duration ?? 1), onEditingChanged: { editing in
                    scrubbing = editing
                    if !editing, playback.isPlaying { start(from: position) } else if !editing, let p = perf { cursor = p.cursor(at: position) }
                })
                .tint(Theme.forest)
                .accessibilityLabel("재생 위치")
                Text(timeText(perf?.duration ?? 0)).font(.callout.monospacedDigit()).foregroundStyle(Theme.muted)
            }
            HStack(spacing: 12) {
                Button { position = 0; cursor = []; if playback.isPlaying { start(from: 0) } } label: {
                    Label("처음으로", systemImage: "backward.end.fill").frame(minHeight: 52)
                }
                .buttonStyle(SecondaryButtonStyle())
                Spacer(minLength: 8)
                Button { playback.isPlaying ? pause() : start(from: position) } label: {
                    Label(playback.isPlaying ? "일시정지" : "재생", systemImage: playback.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title3.weight(.semibold)).frame(minWidth: 180, minHeight: 52)
                }
                .buttonStyle(PrimaryButtonStyle())
                Spacer(minLength: 8)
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
        .padding(.horizontal).padding(.vertical, 12)
        .background(.bar)
    }

    private var handText: String { hand == .both ? "양손" : hand == .left ? "왼손만" : "오른손만" }

    private func timeText(_ s: Double) -> String { String(format: "%d:%02d", Int(s) / 60, Int(s) % 60) }

    private func rebuild() { perf = PerformanceBuilder.movement(score, qpm: qpm, hand: hand) }

    private func start(from: Double) {
        if perf == nil { rebuild() }
        guard let p = perf else { return }
        let from = from >= p.duration - 0.5 ? 0 : from
        model.play(p, from: from) { position = 0; cursor = [] }
    }

    private func pause() {
        position = playback.elapsed() ?? position
        model.stopPlayback()
    }

    /// Tempo, hand or output changed: keep the same place in the music.
    private func restartKeepingPlace() {
        let wasPlaying = playback.isPlaying
        let t = playback.elapsed() ?? position
        let ratio = (perf?.duration ?? 0) > 0 ? t / perf!.duration : 0
        model.stopPlayback()
        rebuild()
        guard let p = perf else { return }
        position = min(p.duration, ratio * p.duration)     // tempo / hand changes scale time uniformly
        if wasPlaying { start(from: position) }
    }
}
