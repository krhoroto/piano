import SwiftUI
import MoonlightCore

/// The on-screen keyboard is the main "where do I play?" guide — large, always at the bottom, with a
/// stable range for the whole phrase so it never jumps around between notes.
///
/// Every state uses shape/text as well as colour:
///  - next key: filled with the hand colour + "R"/"L"
///  - you pressed the right key: green with a check
///  - you pressed a key that isn't expected: red with an ✕
///  - other keys you are holding: dot
struct PianoKeyboardView: View {
    /// Lowest/highest MIDI pitch to show (the view widens it to whole octaves C…B).
    var range: ClosedRange<Int>
    /// Next keys to play, with the hand (nil = edition gives no hand).
    var targets: [Int: Hand?] = [:]
    /// Keys currently held down (hardware or on-screen).
    var held: Set<Int> = []
    /// Keys that count as correct right now (the current group). Held keys outside this set are shown as wrong.
    var expected: Set<Int>? = nil
    /// When set, keys can be tapped (practice without a piano). Never counted toward progress.
    var onPress: ((Int, Bool) -> Void)? = nil

    private static let blackPCs: Set<Int> = [1, 3, 6, 8, 10]
    private var lo: Int { max(21, range.lowerBound - range.lowerBound % 12) }               // down to C
    private var hi: Int { min(108, range.upperBound + (11 - range.upperBound % 12)) }       // up to B
    private var whites: [Int] { (lo...hi).filter { !Self.blackPCs.contains($0 % 12) } }

    var body: some View {
        GeometryReader { geo in
            let ws = whites
            let w = geo.size.width / CGFloat(max(ws.count, 1))
            let h = geo.size.height
            ZStack(alignment: .topLeading) {
                ForEach(Array(ws.enumerated()), id: \.element) { i, p in
                    key(p, black: false, width: w, height: h)
                        .offset(x: CGFloat(i) * w)
                }
                ForEach(Array((lo...hi).filter { Self.blackPCs.contains($0 % 12) }), id: \.self) { p in
                    let idx = ws.filter { $0 < p }.count
                    key(p, black: true, width: w * 0.62, height: h * 0.62)
                        .offset(x: CGFloat(idx) * w - w * 0.31)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilitySummary)
    }

    @ViewBuilder
    private func key(_ p: Int, black: Bool, width: CGFloat, height: CGFloat) -> some View {
        let st = state(p)
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: black ? 3 : 4)
                .fill(fill(st, black: black))
                .overlay(RoundedRectangle(cornerRadius: black ? 3 : 4).stroke(Color.black.opacity(0.35), lineWidth: 1))
            VStack(spacing: 2) {
                if let t = label(st) {
                    Text(t).font(black ? .callout.weight(.heavy) : .title3.weight(.heavy))
                        .foregroundStyle(.white)
                } else if st == .held {
                    Circle().fill(black ? Color.white : Theme.midnight).frame(width: 8, height: 8)
                }
                if !black && p % 12 == 0 {
                    Text("C\(p / 12 - 1)").font(.system(size: 10)).foregroundStyle(st == .none ? Color.secondary : Color.white)
                }
            }
            .padding(.bottom, black ? 6 : 8)
        }
        .frame(width: width, height: height)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in if !held.contains(p) { onPress?(p, true) } }
            .onEnded { _ in onPress?(p, false) },
                 including: onPress == nil ? .none : .all)
        .accessibilityElement()
        .accessibilityIdentifier("key-\(p)")
        .accessibilityValue(st.rawValue)
        .accessibilityLabel(noteName(p) + (label(st).map { " \($0)" } ?? ""))
        .accessibilityAddTraits(onPress != nil ? .isButton : [])
    }

    enum KeyState: String { case none, targetR = "target", targetL = "target-left", targetAny = "target-any", correct, wrong, held }

    private func state(_ p: Int) -> KeyState {
        if held.contains(p) {
            if let e = expected { return e.contains(p) ? .correct : .wrong }
            return .held
        }
        if let h = targets[p] {
            switch h { case .some(.R): return .targetR; case .some(.L): return .targetL; default: return .targetAny }
        }
        return .none
    }

    private func fill(_ s: KeyState, black: Bool) -> Color {
        switch s {
        case .targetR: return Theme.rightHand
        case .targetL: return Theme.leftHand
        case .targetAny: return Theme.gold
        case .correct: return Theme.correct
        case .wrong: return Theme.wrong
        case .held: return black ? Theme.muted : Theme.muted.opacity(0.45)
        case .none: return black ? Color(white: 0.12) : .white
        }
    }

    private func label(_ s: KeyState) -> String? {
        switch s {
        case .targetR: return "R"
        case .targetL: return "L"
        case .targetAny: return "•"
        case .correct: return "✓"
        case .wrong: return "✕"
        default: return nil
        }
    }

    private func noteName(_ p: Int) -> String {
        let names = ["도", "도♯", "레", "레♯", "미", "파", "파♯", "솔", "솔♯", "라", "라♯", "시"]
        return "\(names[p % 12])\(p / 12 - 1)"
    }

    private var accessibilitySummary: String {
        let r = targets.values.filter { $0 == .R }.count, l = targets.values.filter { $0 == .L }.count
        return targets.isEmpty ? "피아노 건반" : "피아노 건반. 다음에 칠 건반: 오른손 \(r)개, 왼손 \(l)개"
    }
}

/// Small legend that sits right above the keyboard.
struct KeyboardLegend: View {
    var showFeedback = true
    var body: some View {
        HStack(spacing: 14) {
            legend(Theme.leftHand, "L", "왼손")
            legend(Theme.rightHand, "R", "오른손")
            if showFeedback {
                legend(Theme.correct, "✓", "맞음")
                legend(Theme.wrong, "✕", "다른 건반")
            }
            Spacer()
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
    private func legend(_ c: Color, _ mark: String, _ text: String) -> some View {
        HStack(spacing: 5) {
            Text(mark).font(.caption.weight(.heavy)).foregroundStyle(.white)
                .frame(width: 20, height: 20).background(c, in: RoundedRectangle(cornerRadius: 4))
            Text(text)
        }
    }
}
