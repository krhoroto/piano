import XCTest
@testable import MoonlightCore

/// Diagnostic (skipped unless DYNCAL is set): median rendered velocity under each printed level.
final class DynCalDiag: XCTestCase {
    func testDump() throws {
        guard let dir = ProcessInfo.processInfo.environment["DYNCAL"] else { throw XCTSkip("diag") }
        let levels = ["ppp","pp","p","mp","mf","f","ff","fff"]
        for id in ["chopin_ballade_1","chopin_ballade_4","beethoven_pathetique_2","beethoven_pathetique_3","chopin_etude_10_12","liszt_campanella"] {
            let url = URL(fileURLWithPath: "\(dir)/\(id)/piece.json")
            guard let data = try? Data(contentsOf: url) else { print("DYN \(id) missing"); continue }
            let m = try PlayableMusic.library(data)
            let marks = m.dynamics.filter { levels.contains($0.text) }.sorted { $0.q < $1.q }
            for style in InterpretationStyle.all {
                let p = ExpressiveRenderer.render(m, style: style)
                var by: [String: [Int]] = [:]
                for n in p.notes {
                    guard let mk = marks.last(where: { $0.q <= n.scoreQ + 1e-6 }) else { continue }
                    by[mk.text, default: []].append(n.velocity)
                }
                let row = levels.compactMap { l -> String? in
                    guard let v = by[l], v.count >= 40 else { return nil }
                    let s = v.sorted(); return "\(l)=\(s[s.count/2])"
                }.joined(separator: " ")
                print("DYN \(id) \(style.id) \(row)")
            }
        }
    }
}
