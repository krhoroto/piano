import SwiftUI
import MoonlightCore

/// For an imported MIDI file there is no engraved score: a piano roll shows what is sounding.
/// Notes scroll right-to-left past a playhead; right hand blue, left hand orange (as on the keyboard).
struct PianoRollView: View {
    let performance: Performance
    let position: Double            // seconds
    var window: Double = 8          // seconds visible

    var body: some View {
        Canvas { ctx, size in
            let lo = max(21, (performance.notes.map(\.pitch).min() ?? 48) - 2)
            let hi = min(108, (performance.notes.map(\.pitch).max() ?? 84) + 2)
            let rows = CGFloat(max(12, hi - lo + 1))
            let rowH = size.height / rows
            let head = size.width * 0.25
            let pxPerSec = size.width / window
            // black-key rows a shade darker, C rows labelled
            for p in lo...hi {
                let y = size.height - CGFloat(p - lo + 1) * rowH
                if [1, 3, 6, 8, 10].contains(p % 12) {
                    ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: rowH)), with: .color(Theme.midnight.opacity(0.05)))
                }
                if p % 12 == 0 {
                    ctx.draw(Text("C\(p / 12 - 1)").font(.caption2).foregroundColor(Theme.muted), at: CGPoint(x: 18, y: y + rowH / 2))
                }
            }
            // bar lines
            for b in performance.barTimes where b.sec > position - head / pxPerSec && b.sec < position + window {
                let x = head + CGFloat(b.sec - position) * pxPerSec
                ctx.fill(Path(CGRect(x: x, y: 0, width: 1, height: size.height)), with: .color(Theme.midnight.opacity(0.12)))
            }
            let t0 = position - Double(head / pxPerSec), t1 = position + window
            for n in performance.notes where n.offSec > t0 && n.onSec < t1 {
                let x = head + CGFloat(n.onSec - position) * pxPerSec
                let w = max(3, CGFloat(n.offSec - n.onSec) * pxPerSec)
                let y = size.height - CGFloat(n.pitch - lo + 1) * rowH
                let sounding = n.onSec <= position && n.offSec >= position
                let base: Color = n.hand == .L ? Color(red: 0.76, green: 0.25, blue: 0.05) : Color(red: 0.11, green: 0.31, blue: 0.85)
                let r = CGRect(x: x, y: y + 1, width: w, height: max(2, rowH - 2))
                ctx.fill(Path(roundedRect: r, cornerRadius: min(4, rowH / 3)),
                         with: .color(base.opacity(sounding ? 1 : 0.35 + 0.4 * Double(n.velocity) / 127)))
            }
            ctx.fill(Path(CGRect(x: head - 1, y: 0, width: 2, height: size.height)), with: .color(Theme.forest))
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityLabel("피아노 롤: 가져온 MIDI 파일에는 악보가 없어 음의 높이와 길이를 막대로 보여 줘요")
    }
}
