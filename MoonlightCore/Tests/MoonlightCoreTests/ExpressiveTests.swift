import XCTest
@testable import MoonlightCore

/// The expressive renderer (ADR-007) and the listening-library data it reads.
final class ExpressiveTests: XCTestCase {
    func fixture(_ name: String) throws -> Data {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")
                ?? Bundle.module.url(forResource: name, withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try Data(contentsOf: url)
    }

    func testLibraryPieceDecodes() throws {
        let m = try PlayableMusic.library(fixture("chopin_noc_9_2"))
        XCTAssertEqual(m.id, "chopin_noc_9_2")
        XCTAssertGreaterThan(m.notes.count, 1000)
        XCTAssertFalse(m.dynamics.isEmpty); XCTAssertFalse(m.pedal.isEmpty); XCTAssertFalse(m.slurs.isEmpty)
        XCTAssertFalse(m.tempoMap.isEmpty)
        XCTAssertEqual(m.period, .romantic)
        XCTAssertTrue(m.notes.allSatisfy { $0.id.hasPrefix("n") })
        let b = try PlayableMusic.library(fixture("bach_wtc1_01p"))
        XCTAssertEqual(b.period, .baroque)
    }

    func testDurationFollowsTempoMap() throws {
        let m = try PlayableMusic.library(fixture("chopin_noc_9_2"))
        let p = ExpressiveRenderer.render(m, style: .score)
        // curated typical duration 270 s; rubato, rit. and the final ritardando may add a little
        XCTAssertGreaterThan(p.duration, 230); XCTAssertLessThan(p.duration, 340)
        XCTAssertEqual(p.notes.map(\.onSec), p.notes.map(\.onSec).sorted())
        XCTAssertTrue(p.notes.allSatisfy { $0.offSec > $0.onSec && $0.velocity >= 24 && $0.velocity <= 118 })
        let fast = ExpressiveRenderer.render(m, style: .score, speed: 1.25)
        XCTAssertLessThan(fast.duration, p.duration * 0.85)
    }

    func testLeftHandIsNotWeak() throws {
        // the reported bug: in two-hand playback the left hand sounded much softer than the right
        for id in ["chopin_noc_9_2", "bach_wtc1_01p"] {
            let m = try PlayableMusic.library(fixture(id))
            let p = ExpressiveRenderer.render(m, style: .score)
            let l = p.notes.filter { $0.hand == .L }.map { Double($0.velocity) }
            let r = p.notes.filter { $0.hand != .L }.map { Double($0.velocity) }
            let ml = l.reduce(0, +) / Double(max(1, l.count)), mr = r.reduce(0, +) / Double(max(1, r.count))
            XCTAssertGreaterThan(ml, mr - 10, "\(id): left \(ml) vs right \(mr)")
        }
        let mv = try ScoreLibrary.loadBundled("moonlight_1")
        let m = PlayableMusic.movement(mv, marks: try fixture("moonlight_1_marks"), qpm: 56)
        let p = ExpressiveRenderer.render(m, style: .score)
        let bass = p.notes.filter { $0.hand == .L }.map(\.velocity)
        let triplets = p.notes.filter { n in n.hand == .R && mv.notes.first(where: { $0.id == n.noteID })?.voice.contains("VB") == true }.map(\.velocity)
        XCTAssertGreaterThanOrEqual(Double(bass.reduce(0, +)) / Double(bass.count), Double(triplets.reduce(0, +)) / Double(triplets.count) - 2,
                                    "Moonlight I: the bass octaves carry at least as much as the accompanying triplets")
    }

    func testDeterministicAndStylesDiffer() throws {
        let m = try PlayableMusic.library(fixture("chopin_noc_9_2"))
        let a = ExpressiveRenderer.render(m, style: .kissin), b = ExpressiveRenderer.render(m, style: .kissin)
        XCTAssertEqual(a.notes, b.notes)
        let c = ExpressiveRenderer.render(m, style: .gould)
        XCTAssertNotEqual(a.notes.map(\.velocity), c.notes.map(\.velocity))
        let range = { (p: Performance) -> Int in (p.notes.map(\.velocity).max() ?? 0) - (p.notes.map(\.velocity).min() ?? 0) }
        XCTAssertGreaterThan(range(ExpressiveRenderer.render(m, style: .horowitz)), range(c), "Horowitz preset has the wider dynamic range")
        XCTAssertTrue(c.pedals.isEmpty, "Gould preset never pedals")
        XCTAssertEqual(a.pedalSource, "edition")
    }

    func testHandSelectionAndPedalAlternation() throws {
        let m = try PlayableMusic.library(fixture("chopin_noc_9_2"))
        let l = ExpressiveRenderer.render(m, style: .score, hand: .left)
        XCTAssertTrue(l.notes.allSatisfy { $0.hand == .L })
        let p = ExpressiveRenderer.render(m, style: .score)
        XCTAssertEqual(p.pedals.first?.down, true)
        for (x, y) in zip(p.pedals, p.pedals.dropFirst()) { XCTAssertNotEqual(x.down, y.down); XCTAssertLessThanOrEqual(x.atSec, y.atSec) }
        XCTAssertEqual(p.pedals.last?.down, false)
        XCTAssertFalse(p.barTimes.isEmpty)
        XCTAssertEqual(p.bar(at: 0), p.barTimes.first?.bar)
    }

    func testOrnamentsAndHairpins() {
        var notes = [PlayableNote(id: "a", q: 0, dur: 2, pitch: 72, hand: .R, flags: NoteFlag.trill),
                     PlayableNote(id: "b", q: 0, dur: 2, pitch: 48, hand: .L)]
        for k in 0..<8 { notes.append(PlayableNote(id: "c\(k)", q: 2 + Double(k), dur: 1, pitch: 60 + (k % 3), hand: .R)) }
        var m = PlayableMusic(id: "t", notes: notes)
        m.tempoMap = [TempoPoint(q: 0, qpm: 60)]
        m.bars = [BarStart(q: 0, bar: 1), BarStart(q: 4, bar: 2), BarStart(q: 8, bar: 3)]
        m.hairpins = [SpanMark(q: 2, q2: 9, text: "cresc")]
        m.startDynamic = "p"
        let p = ExpressiveRenderer.render(m, style: .score)
        let trill = p.notes.filter { $0.noteID == "a" }
        XCTAssertGreaterThan(trill.count, 10, "a trill is realised as an alternation")
        XCTAssertEqual(Set(trill.map(\.pitch)).count, 2)
        let c = p.notes.filter { $0.noteID.hasPrefix("c") }.map(\.velocity)
        XCTAssertGreaterThan(c.last! - c.first!, 6, "crescendo hairpin raises the level")
    }

    func testMoonlightMovementsWithMarks() throws {
        for (i, qpm) in [(1, 56.0), (2, 168.0), (3, 168.0)] {
            let a = try ScoreLibrary.loadBundled("moonlight_\(i)")
            let m = PlayableMusic.movement(a, marks: try fixture("moonlight_\(i)_marks"), qpm: qpm)
            XCTAssertFalse(m.dynamics.isEmpty)
            let p = ExpressiveRenderer.render(m, style: .score)
            XCTAssertGreaterThan(p.duration, 60)
            XCTAssertGreaterThanOrEqual(p.notes.count, a.notes.filter { !$0.tieContinuation }.count)
            let ids = Set(a.notes.map(\.id))
            XCTAssertTrue(p.notes.allSatisfy { ids.contains($0.noteID) }, "cursor IDs are the app's note IDs")
            if i == 1 { XCTAssertEqual(p.pedalSource, "auto (bass changes)") }
            if i == 3 { XCTAssertEqual(p.pedalSource, "edition") }
        }
    }
}
