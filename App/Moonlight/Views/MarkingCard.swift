import SwiftUI
import MoonlightCore

/// The explanation of a tapped score marking: what is printed, its name, what it means and how to play it.
/// Floats over the bottom of the score; closes with ✕ or by tapping another marking.
struct MarkingCard: View {
    let key: String
    var onClose: () -> Void

    var body: some View {
        if let e = MarkingGlossary.explain(key) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(e.title).font(.system(size: 26, weight: .semibold, design: .serif).italic())
                        .foregroundStyle(Theme.goldInk).lineLimit(2).minimumScaleFactor(0.6)
                    Text(e.name).font(.headline).foregroundStyle(Theme.midnight)
                    Spacer()
                    Button(action: onClose) {
                        Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .foregroundStyle(Theme.midnight)
                    .accessibilityLabel("설명 닫기")
                }
                Text(e.meaning).font(.title3.weight(.medium)).foregroundStyle(Theme.midnight)
                    .fixedSize(horizontal: false, vertical: true)
                if let h = e.howTo {
                    Label { Text(h).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "hand.point.up.left") }
                        .font(.body).foregroundStyle(Theme.midnight)
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 14)
            .frame(maxWidth: 620, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.gold.opacity(0.6), lineWidth: 1.5))
            .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
            .padding(12)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("marking-card")
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

/// Small hint shown once above a score: markings can be tapped.
struct TapHint: View {
    var body: some View {
        Label("악보의 기호(셈여림, 빠르기말, 페달, 손가락 번호…)를 누르면 뜻이 나와요", systemImage: "hand.tap")
            .font(.footnote).foregroundStyle(Theme.muted)
    }
}
