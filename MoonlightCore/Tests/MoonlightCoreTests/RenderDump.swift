import XCTest
@testable import MoonlightCore

/// Diagnostic: RENDERDUMP=<Library dir> RENDEROUT=<dir> [RENDERIDS=a,b] [RENDERSTYLES=score,kissin]
/// writes <id>.<style>.json with every rendered note, for tools/perfcal/compare.py.
final class RenderDump: XCTestCase {
    func testDump() throws {
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["RENDERDUMP"], let out = env["RENDEROUT"] else { throw XCTSkip("diag") }
        let ids = (env["RENDERIDS"] ?? "chopin_ballade_1").split(separator: ",").map(String.init)
        let styles = (env["RENDERSTYLES"] ?? "score").split(separator: ",").map(String.init)
        for id in ids {
            let m: PlayableMusic
            if id.hasPrefix("moonlight_"), let nota = env["NOTATION"] {
                let a = try ScoreLibrary.loadBundled(id)
                m = PlayableMusic.movement(a, marks: try Data(contentsOf: URL(fileURLWithPath: "\(nota)/\(id)/marks.json")),
                                           qpm: PerformanceBuilder.concertQPM(a.movement))
            } else {
                m = try PlayableMusic.library(try Data(contentsOf: URL(fileURLWithPath: "\(dir)/\(id)/piece.json")))
            }
            for s in styles {
                let p = ExpressiveRenderer.render(m, style: InterpretationStyle.named(s))
                let rows: [[String: Any]] = p.notes.map { n in
                    ["id": n.noteID, "sq": n.scoreQ, "p": n.pitch, "h": n.hand == .L ? 1 : 0,
                     "on": n.onSec, "off": n.offSec, "vel": n.velocity]
                }
                let src: [[String: Any]] = m.notes.map { n in
                    ["id": n.id, "q": n.q, "g": n.graceQ, "dur": n.dur, "p": n.pitch, "h": n.hand == .L ? 1 : 0, "v": n.voice, "bar": n.bar]
                }
                let meters = m.meters.map { [$0.q, Double($0.num), Double($0.den)] }
                let peds: [[Double]] = p.pedals.map { [$0.atSec, $0.down ? 1 : 0] }
                let obj: [String: Any] = ["notes": rows, "src": src, "meters": meters, "pedals": peds]
                let json = try JSONSerialization.data(withJSONObject: obj)
                try json.write(to: URL(fileURLWithPath: "\(out)/\(id).\(s).json"))
            }
        }
    }
}
