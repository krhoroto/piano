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
                .preferredColorScheme(.light)   // palette is designed and contrast-checked for light only
                .onChange(of: phase) { _, p in
                    if p == .active { model.foregrounded() }
                    if p == .background { model.session?.interrupt(); model.persist() }   // autosave on interruption
                }
        }
    }
}

/// Design system. Light appearance only: every pair below is checked against WCAG 2.1 AA
/// (text ≥ 4.5:1, large text and UI parts ≥ 3:1). Ratios are noted on light canvas / white.
enum Theme {
    static let midnight = Color(red: 0x17 / 255, green: 0x23 / 255, blue: 0x21 / 255)  // ink 14.3 / 16.2
    static let forest = Color(red: 0x36 / 255, green: 0x5B / 255, blue: 0x55 / 255)    // brand, 6.7 / 7.5; white on forest 7.5
    static let gold = Color(red: 0xC1 / 255, green: 0xA3 / 255, blue: 0x6D / 255)      // decoration only (never text, never on its own)
    static let goldInk = Color(red: 0x7A / 255, green: 0x5C / 255, blue: 0x1E / 255)   // gold for text / icons, 5.5 / 6.2
    static let ivory = Color(red: 0xF4 / 255, green: 0xF1 / 255, blue: 0xE8 / 255)
    static let canvas = Color(red: 0xF7 / 255, green: 0xF5 / 255, blue: 0xEF / 255)    // page background
    static let surface = Color.white                                                  // cards
    static let hairline = Color(red: 0x17 / 255, green: 0x23 / 255, blue: 0x21 / 255).opacity(0.10)
    static let muted = Color(red: 0x5E / 255, green: 0x6B / 255, blue: 0x65 / 255)     // secondary text, 4.9 / 5.6
    // Hand colours: blue / orange is distinguishable for common colour-vision deficiencies.
    // Always paired with an "R"/"L" label, never colour alone. White label on both ≥ 5:1.
    static let rightHand = Color(red: 0x1D / 255, green: 0x4E / 255, blue: 0xD8 / 255)   // #1D4ED8 6.7
    static let leftHand = Color(red: 0xC2 / 255, green: 0x41 / 255, blue: 0x0C / 255)    // #C2410C 5.2
    // Feedback colours are always paired with ✓ / ✕ marks.
    static let correct = Color(red: 0x16 / 255, green: 0x65 / 255, blue: 0x34 / 255)    // #166534 7.1
    static let wrong = Color(red: 0xB9 / 255, green: 0x1C / 255, blue: 0x1C / 255)      // #B91C1C 6.5
    static func title(_ s: CGFloat = 28) -> Font { .system(size: s, weight: .semibold, design: .serif) }
}

/// One filled action per screen: forest fill, white label (7.5:1).
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.horizontal, 20).padding(.vertical, 12)
            .frame(minHeight: 48)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isEnabled ? Theme.forest : Theme.muted.opacity(0.55)))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Everything else that is a button: white surface, forest label (7.5:1), visible 1.5 pt border (≥ 3:1).
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(isEnabled ? Theme.forest : Theme.muted)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(configuration.isPressed ? Theme.forest.opacity(0.08) : Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isEnabled ? Theme.forest.opacity(0.75) : Theme.muted.opacity(0.5), lineWidth: 1.5))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

extension View {
    /// Card surface used on every screen: white, hairline border, soft shadow.
    func cardSurface(_ radius: CGFloat = 16) -> some View {
        self.background(Theme.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
            .shadow(color: Theme.midnight.opacity(0.05), radius: 8, y: 3)
    }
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
                ListeningView(playback: model.playback).tabItem { Label("감상", systemImage: "music.quarternote.3") }.tag(4)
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
