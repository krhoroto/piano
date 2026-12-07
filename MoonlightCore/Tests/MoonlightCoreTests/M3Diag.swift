import XCTest
@testable import MoonlightCore

/// Diagnostic (skipped unless M3DIAG is set): first bars of Moonlight III, LH vs RH onsets.
final class M3Diag: XCTestCase {
    func testDump() throws {
        guard ProcessInfo.processInfo.environment["M3DIAG"] != nil else { throw XCTSkip("diag") }
        let a = try ScoreLibrary.loadBundled("moonlight_3")
        let url = Bundle.module.url(forResource: "moonlight_3_marks", withExtension: "json", subdirectory: "Fixtures")!
        let m = PlayableMusic.movement(a, marks: try Data(contentsOf: url), qpm: 160)
        for style in InterpretationStyle.all {
            let p = ExpressiveRenderer.render(m, style: style)
            let first = p.notes.filter { $0.scoreQ < 8.5 }.sorted { $0.onSec < $1.onSec }
            print("STYLE \(style.id)")
            for n in first { print(String(format: "  q=%.3f %@ p=%d on=%.3f off=%.3f v=%d", n.scoreQ, n.hand == .L ? "L" : "R", n.pitch, n.onSec, n.offSec, n.velocity)) }
        }
    }
}
