import SwiftUI
import MoonlightCore

@main
struct MoonlightApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .tint(Theme.forest)
                .onChange(of: phase) { _, p in
                    if p == .active { model.foregrounded() }
                    if p == .background { model.session?.interrupt(); model.persist() }   // autosave on interruption
                }
        }
    }
}

enum Theme {
    static let midnight = Color(red: 0x17 / 255, green: 0x23 / 255, blue: 0x21 / 255)
    static let forest = Color(red: 0x36 / 255, green: 0x5B / 255, blue: 0x55 / 255)
    static let gold = Color(red: 0xC1 / 255, green: 0xA3 / 255, blue: 0x6D / 255)
    static let ivory = Color(red: 0xF4 / 255, green: 0xF1 / 255, blue: 0xE8 / 255)
    static let muted = Color(red: 0x87 / 255, green: 0x94 / 255, blue: 0x8E / 255)
    // Hand colours: blue / orange is distinguishable for common colour-vision deficiencies.
    // Always paired with an "R"/"L" label, never colour alone.
    static let rightHand = Color(red: 0x1D / 255, green: 0x4E / 255, blue: 0xD8 / 255)   // #1D4ED8
    static let leftHand = Color(red: 0xC2 / 255, green: 0x41 / 255, blue: 0x0C / 255)    // #C2410C
    // Feedback colours are always paired with ✓ / ✕ marks.
    static let correct = Color(red: 0x15 / 255, green: 0x80 / 255, blue: 0x3D / 255)    // #15803D
    static let wrong = Color(red: 0xB9 / 255, green: 0x1C / 255, blue: 0x1C / 255)      // #B91C1C
    static func title(_ s: CGFloat = 28) -> Font { .system(size: s, weight: .semibold, design: .serif) }
}

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @State private var tab = 0

    var body: some View {
        if !model.data.onboardingDone {
            OnboardingView()
        } else {
            TabView(selection: $tab) {
                HomeView().tabItem { Label("오늘", systemImage: "sun.horizon") }.tag(0)
                PlayView().tabItem { Label("연주", systemImage: "pianokeys") }.tag(1)
                GrowthView().tabItem { Label("성장", systemImage: "chart.line.uptrend.xyaxis") }.tag(2)
                LibraryView().tabItem { Label("라이브러리", systemImage: "books.vertical") }.tag(3)
            }
            .overlay(alignment: .top) {
                if let err = model.saveError {
                    Text(err).font(.footnote).padding(8).background(.thinMaterial, in: Capsule()).padding(.top, 4)
                        .accessibilityLabel("저장 경고: \(err)")
                }
            }
        }
    }
}

/// Connection status chip — distinguishes 감지 / 입력 확인 / 끊김 with text + symbol, not color alone.
struct ConnectionChip: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        let s = model.connection.state
        let symbol = s == .verified ? "checkmark.circle.fill" : s == .detected ? "dot.radiowaves.left.and.right" : s == .error ? "exclamationmark.triangle" : "cable.connector.slash"
        NavigationLink { DiagnosticsView() } label: {
            Label(model.connection.userLabelKo, systemImage: symbol)
                .font(.subheadline).padding(.horizontal, 12).frame(minHeight: 44)
                .background(Theme.forest.opacity(s == .verified ? 0.18 : 0.08), in: Capsule())
        }
        .accessibilityHint("연결 진단과 문제 해결 보기")
    }
}
