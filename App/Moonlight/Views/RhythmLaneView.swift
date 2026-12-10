import SwiftUI
import MoonlightCore

/// Score time (quarters from the phrase start) as a function of wall time.
/// 따라치기: runs at the practice tempo up to the next note and waits there for you.
/// 템포 / 듣기: runs continuously. Read every frame by `RhythmLaneView`.
final class LaneClock {
    private(set) var anchorDate = Date()
    private(set) var anchorQ = 0.0
    private(set) var rate = 0.0               // quarters per second
    private(set) var limitQ = Double.infinity

    func now(_ d: Date = Date()) -> Double { min(limitQ, anchorQ + max(0, d.timeIntervalSince(anchorDate)) * rate) }
    func isWaiting(_ d: Date = Date()) -> Bool { limitQ.isFinite && now(d) >= limitQ - 1e-6 }
    func set(q: Double, rate: Double, limit: Double = .infinity, at d: Date = Date()) {
        anchorDate = d; anchorQ = q; self.rate = rate; limitQ = max(limit, q)
    }
}

struct LaneBlock: Hashable {
    let start: Double      // quarters from phrase start
    let length: Double
    let hand: Hand?
    let finger: Int?
    var printed = true     // finger printed in the score; false = app suggestion (drawn lighter, italic)
    let active: Bool       // part of what you play now (other hand greyed in single-hand practice)
}

/// A visual metronome + "how long until the next note" bar.
/// Notes travel right-to-left toward the 지금 line; their length is their duration, beat lines and
/// numbers show the pulse, and the beat dot flashes on every beat.
struct RhythmLaneView: View {
    let blocks: [LaneBlock]
    let clock: LaneClock
    let beatQ: Double                 // quarters per counted beat (2 for 𝅗𝅥 beats)
    let barQ: Double                  // quarters per bar
    let firstBarOffsetQ: Double       // where in its bar the phrase starts
    let firstBarNumber: Int
    var paused = false
    var waitingHint = "누르면 계속"

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: paused)) { tl in
            Canvas { ctx, size in draw(&ctx, size, tl.date) }
        }
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.hairline))
        .accessibilityElement()
        .accessibilityIdentifier("rhythm-lane")
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let q = clock.now()
        guard let next = blocks.filter({ $0.active && $0.start > q + 1e-6 }).map(\.start).min() else { return "박자 막대" }
        return String(format: "박자 막대. 다음 음까지 %.1f박", (next - q) / beatQ)
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize, _ date: Date) {
        let q = clock.now(date)
        let x0 = size.width * 0.2
        let ahead = max(barQ, 4 * beatQ) * 1.05
        let ppq = (size.width - x0 - 8) / ahead
        func x(_ t: Double) -> CGFloat { x0 + CGFloat(t - q) * ppq }
        let top: CGFloat = 20, rowH = (size.height - top - 8) / 2

        // beat grid + numbers
        let beatsPerBar = max(1, Int((barQ / beatQ).rounded()))
        let tStart = q - Double(x0 / ppq), tEnd = q + ahead
        var b = ((tStart + firstBarOffsetQ) / beatQ).rounded(.down)
        while b * beatQ - firstBarOffsetQ <= tEnd {
            let t = b * beatQ - firstBarOffsetQ
            let beatInBar = ((Int(b) % beatsPerBar) + beatsPerBar) % beatsPerBar
            let isBar = beatInBar == 0
            let xx = x(t)
            if xx >= 0 && xx <= size.width {
                var p = Path(); p.move(to: CGPoint(x: xx, y: top)); p.addLine(to: CGPoint(x: xx, y: size.height - 6))
                ctx.stroke(p, with: .color(Theme.midnight.opacity(isBar ? 0.35 : 0.12)), lineWidth: isBar ? 2 : 1)
                let label = isBar ? "\(firstBarNumber + Int(((t + firstBarOffsetQ) / barQ).rounded(.down)))마디" : "\(beatInBar + 1)"
                ctx.draw(Text(label).font(.caption2.weight(isBar ? .semibold : .regular)).foregroundStyle(Theme.muted),
                         at: CGPoint(x: xx + 3, y: 9), anchor: .leading)
            }
            b += 1
        }

        // note blocks: R row on top, L row below
        for blk in blocks where blk.start + blk.length >= tStart && blk.start <= tEnd {
            let row: CGFloat = blk.hand == .L ? 1 : 0
            let y = top + row * rowH + 3
            let w = max(6, CGFloat(blk.length) * ppq - 2)
            let r = CGRect(x: x(blk.start), y: y, width: w, height: rowH - 6)
            let past = blk.start + blk.length < q
            let base = blk.hand == .L ? Theme.leftHand : blk.hand == .R ? Theme.rightHand : Theme.forest
            let color = !blk.active ? Theme.muted.opacity(0.25) : past ? base.opacity(0.25) : base
            ctx.fill(Path(roundedRect: r, cornerRadius: 5), with: .color(color))
            if let f = blk.finger, blk.active, w >= 14, !past {
                ctx.draw(Text("\(f)").font(blk.printed ? .caption.weight(.heavy) : .caption.weight(.semibold).italic())
                            .foregroundStyle(.white.opacity(blk.printed ? 1 : 0.8)), at: CGPoint(x: r.minX + 8, y: r.midY))
            }
        }

        // 지금 line + beat pulse
        let phase = ((q + firstBarOffsetQ) / beatQ).truncatingRemainder(dividingBy: 1)
        let flash = paused ? 0 : max(0, 1 - (phase < 0 ? phase + 1 : phase) * 3.5)
        var now = Path(); now.move(to: CGPoint(x: x0, y: top - 2)); now.addLine(to: CGPoint(x: x0, y: size.height - 4))
        ctx.stroke(now, with: .color(Theme.midnight), lineWidth: 3)
        let dot = CGRect(x: x0 - 7, y: 3, width: 14, height: 14)
        ctx.fill(Path(ellipseIn: dot), with: .color(Theme.forest.opacity(0.25 + 0.75 * flash)))
        if clock.isWaiting(date) {
            let pulse = 0.5 + 0.5 * sin(date.timeIntervalSinceReferenceDate * 5)
            ctx.stroke(Path(roundedRect: CGRect(x: x0 - 10, y: top - 4, width: 20, height: size.height - top), cornerRadius: 8),
                       with: .color(Theme.forest.opacity(0.25 + 0.4 * pulse)), lineWidth: 3)
            ctx.draw(Text(waitingHint).font(.caption.weight(.semibold)).foregroundStyle(Theme.forest),
                     at: CGPoint(x: x0 - 14, y: size.height / 2 + 6), anchor: .trailing)
        } else {
            let beatNo = Int(((q + firstBarOffsetQ) / beatQ).rounded(.down)) % beatsPerBar
            let shown = ((beatNo % beatsPerBar) + beatsPerBar) % beatsPerBar + 1
            ctx.draw(Text("\(shown)").font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.forest.opacity(0.35 + 0.65 * flash)),
                     at: CGPoint(x: x0 - 16, y: size.height / 2 + 8), anchor: .trailing)
        }
    }
}

/// Two small hands; the fingers to use now are filled in the hand colour with their number.
/// Finger numbers: 1 thumb … 5 little finger (both hands).
struct HandFingerView: View {
    let hand: Hand
    let fingers: Set<Int>
    var dimmed = false

    var body: some View {
        Canvas { ctx, size in
            let c = hand == .R ? Theme.rightHand : Theme.leftHand
            let w = size.width, h = size.height
            let palm = CGRect(x: w * 0.18, y: h * 0.52, width: w * 0.64, height: h * 0.44)
            ctx.fill(Path(roundedRect: palm, cornerRadius: w * 0.14), with: .color(Theme.muted.opacity(0.2)))
            // finger index 1…5 left→right for the right hand (thumb on the left), mirrored for the left hand
            let lengths: [CGFloat] = [0.30, 0.44, 0.50, 0.46, 0.36]
            for f in 1...5 {
                let slot = hand == .R ? f - 1 : 5 - f
                let fw = w * 0.13
                let cx = w * 0.16 + CGFloat(slot) * w * 0.17
                let len = h * lengths[f - 1]
                let isThumb = f == 1
                let y = isThumb ? h * 0.48 : h * 0.54 - len
                var rect = CGRect(x: cx - fw / 2, y: y, width: fw, height: len + h * 0.06)
                if isThumb { rect.origin.x += hand == .R ? -w * 0.05 : w * 0.05 }
                let on = fingers.contains(f)
                ctx.fill(Path(roundedRect: rect, cornerRadius: fw / 2), with: .color(on ? c : Theme.muted.opacity(0.32)))
                if on {
                    ctx.draw(Text("\(f)").font(.caption.weight(.heavy)).foregroundStyle(.white), at: CGPoint(x: rect.midX, y: rect.minY + 9))
                }
            }
            ctx.draw(Text(hand == .R ? "오른손" : "왼손").font(.caption2.weight(.semibold)).foregroundStyle(Theme.muted),
                     at: CGPoint(x: w / 2, y: h * 0.80))
        }
        .opacity(dimmed ? 0.4 : 1)
        .accessibilityElement()
        .accessibilityLabel((hand == .R ? "오른손" : "왼손") + (fingers.isEmpty ? " 쉼" : " 손가락 " + fingers.sorted().map(String.init).joined(separator: ", ")))
    }
}
