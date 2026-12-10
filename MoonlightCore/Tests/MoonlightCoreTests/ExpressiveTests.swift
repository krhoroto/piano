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

    func testScoreStyleKeepsASteadyBeat() throws {
        // the user (2026-12-08): "너무 인위적으로 박자를 흔든다 … 정확하고 매끄럽게". The default style moves the
        // tempo only where the edition prints it: outside rit./a tempo/fermatas adjacent beats stay within ~1 %.
        // Learned loudness and voicing are still used.
        for id in ["chopin_noc_9_2", "bach_wtc1_01p"] {
            let m = try PlayableMusic.library(fixture(id))
            XCTAssertTrue(m.notes.contains { $0.shapeVel != 0 }, id)
            let p = ExpressiveRenderer.render(m, style: .score)
            // the beat as heard: the latest onset at each position (grace notes and rolled chords come before it)
            let grace = Set(m.notes.filter { $0.has(NoteFlag.grace) }.map(\.id))
            var onset: [Double: Double] = [:]
            for n in p.notes where !grace.contains(n.noteID) { onset[n.scoreQ] = max(onset[n.scoreQ] ?? -1, n.onSec) }
            let marked = m.agogic.map(\.q)
            let beats = stride(from: 1.0, to: m.endQ - 4, by: 1.0).compactMap { q -> Double? in
                if marked.contains(where: { q >= $0 - 1 && q <= $0 + 10 }) { return nil }
                if m.tempoMap.contains(where: { abs($0.q - q) < 1.5 }) { return nil }
                guard let a = onset[q], let b = onset[q + 1] else { return nil }; return b - a }
            let logs = zip(beats, beats.dropFirst()).map { abs(log($1 / $0)) }.sorted()
            XCTAssertGreaterThan(logs.count, 20, id)
            XCTAssertLessThan(logs[Int(Double(logs.count) * 0.95)], log(1.03), "\(id): the beat must not wobble")
        }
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

    func testFermataPauseComesBeforeTheNextNote() {
        // Tempest bar 2: the pause of a fermata fell AFTER the next note (the Allegro's first note, then a
        // 3 s stall), which made the Largo sound dragged. The held note is held and the next note waits.
        var notes = [PlayableNote(id: "f", q: 0, dur: 2, pitch: 69, hand: .R, flags: NoteFlag.fermata)]
        for k in 0..<6 { notes.append(PlayableNote(id: "n\(k)", q: 2 + Double(k) * 0.5, dur: 0.5, pitch: 60 + k, hand: .R)) }
        var m = PlayableMusic(id: "t", notes: notes)
        m.tempoMap = [TempoPoint(q: 0, qpm: 60)]
        m.bars = [BarStart(q: 0, bar: 1), BarStart(q: 4, bar: 2)]
        m.startDynamic = "mf"
        let p = ExpressiveRenderer.render(m, style: .score)
        func on(_ id: String) -> Double { p.notes.first { $0.noteID == id }!.onSec }
        let held = p.notes.first { $0.noteID == "f" }!
        XCTAssertEqual(on("n0") - on("f"), 2 * 2, accuracy: 0.4, "a fermata holds about twice the written length before the next note")
        XCTAssertGreaterThanOrEqual(held.offSec, on("n0") - 0.01, "the fermata note sounds through its pause")
        // a long note in a slow tempo (Tempest's Largo chords, 4–7 s) is not doubled: the whole hold stays ≤ 5 s
        var m2 = m; m2.tempoMap = [TempoPoint(q: 0, qpm: 30)]
        let p2 = ExpressiveRenderer.render(m2, style: .score)
        let hold2 = p2.notes.first { $0.noteID == "n0" }!.onSec - p2.notes.first { $0.noteID == "f" }!.onSec
        XCTAssertEqual(hold2, 5, accuracy: 0.4, "a 4 s fermata note is held 5 s in all, not 8 s")
        let gaps = (0..<5).map { on("n\($0 + 1)") - on("n\($0)") }
        XCTAssertLessThan(gaps.max()! / gaps.min()!, 1.1, "after the pause the beat goes on evenly, without a stall")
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

    /// Written directions change the sound: legatissimo overlaps notes, sotto voce is softer, staccato is short.
    func testWrittenTouchDirectionsAreHeard() {
        func scale(_ dir: String?) -> [RenderedNote] {
            var notes: [PlayableNote] = []
            for k in 0..<16 { notes.append(PlayableNote(id: "n\(k)", q: Double(k), dur: 1, pitch: 60 + (k % 5), hand: .R)) }
            var m = PlayableMusic(id: "t", notes: notes)
            m.tempoMap = [TempoPoint(q: 0, qpm: 80)]
            m.bars = (0..<4).map { BarStart(q: Double($0 * 4), bar: $0 + 1) }
            m.startDynamic = "mf"
            if let d = dir { m.touch = [SpanMark(q: 0, q2: 16, text: d)] }
            return ExpressiveRenderer.render(m, style: .score).notes.sorted { $0.onSec < $1.onSec }
        }
        func overlap(_ ns: [RenderedNote]) -> Double {
            zip(ns, ns.dropFirst()).map { $0.offSec - $1.onSec }.reduce(0, +) / Double(ns.count - 1)
        }
        func vel(_ ns: [RenderedNote]) -> Double { Double(ns.map(\.velocity).reduce(0, +)) / Double(ns.count) }
        func len(_ ns: [RenderedNote]) -> Double { ns.map { $0.offSec - $0.onSec }.reduce(0, +) / Double(ns.count) }
        let plain = scale(nil)
        XCTAssertLessThan(overlap(plain), 0, "unslurred notes are detached by default")
        XCTAssertGreaterThan(overlap(scale("legato")), 0, "legato joins the notes")
        XCTAssertGreaterThan(overlap(scale("legatissimo")), overlap(scale("legato")) + 0.04, "legatissimo overlaps more")
        XCTAssertLessThan(vel(scale("soft")), vel(plain) - 2, "sotto voce is softer")
        XCTAssertGreaterThan(vel(scale("forza")), vel(plain) + 2, "con forza is stronger")
        XCTAssertLessThan(len(scale("staccato")), len(plain) * 0.7, "sempre staccato is short")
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

/// Reported on the iPad: notes of a chord went missing in 감상. Cause: when two notes of the same
/// pitch overlapped, the earlier one's note-off silenced the new one milliseconds after it started.
final class NoteDropTests: XCTestCase {
    func testNoNoteIsCutOffByAnEarlierSamePitchNote() throws {
        for id in ["chopin_noc_9_2", "bach_wtc1_01p"] {
            let url = try XCTUnwrap(Bundle.module.url(forResource: id, withExtension: "json", subdirectory: "Fixtures"))
            let m = try PlayableMusic.library(Data(contentsOf: url))
            for style in [InterpretationStyle.score, .kissin, .cho, .tsujii] {
                let p = ExpressiveRenderer.render(m, style: style)
                let msgs = p.midiMessages()
                var down: [UInt8: Double] = [:]
                var strikes = 0
                for x in msgs {
                    let pitch = x.bytes[1]
                    switch x.bytes[0] & 0xF0 {
                    case 0x90:
                        XCTAssertNil(down[pitch], "\(id) \(style.id): pitch \(pitch) struck while still down at \(x.sec)")
                        down[pitch] = x.sec; strikes += 1
                    case 0x80:
                        // every key-up belongs to a key that is down, and no strike is cut short
                        let on = try XCTUnwrap(down[pitch], "\(id): note-off without note-on")
                        let nextOn = msgs.contains { $0.bytes[0] & 0xF0 == 0x90 && $0.bytes[1] == pitch && $0.sec == x.sec }
                        if !nextOn { XCTAssertGreaterThanOrEqual(x.sec - on, 0.05, "\(id) \(style.id): pitch \(pitch) cut at \(x.sec)") }
                        down[pitch] = nil
                    default: break
                    }
                }
                XCTAssertTrue(down.isEmpty)
                // merged unisons aside, every rendered note is still struck
                XCTAssertGreaterThan(Double(strikes), Double(p.notes.count) * 0.97)
                XCTAssertTrue(p.notes.allSatisfy { $0.velocity >= 32 }, "soft notes must stay audible on the iPad piano")
            }
        }
    }
}

/// Reported on the iPad (La Campanella, Moonlight III): chords and pedalled runs lost notes. The iPad
/// sampler has a small voice budget and stacked a voice per strike under CC64; long encoded pedal holds
/// (La Campanella: one press for 45 bars) made it far worse.
final class SamplerVoiceTests: XCTestCase {
    func music(_ id: String) throws -> PlayableMusic {
        if id.hasPrefix("moonlight_") {
            let a = try ScoreLibrary.loadBundled(id)
            let url = try XCTUnwrap(Bundle.module.url(forResource: "\(id)_marks", withExtension: "json", subdirectory: "Fixtures"))
            return PlayableMusic.movement(a, marks: try Data(contentsOf: url), qpm: PerformanceBuilder.concertQPM(a.movement))
        }
        let url = try XCTUnwrap(Bundle.module.url(forResource: id, withExtension: "json", subdirectory: "Fixtures"))
        return try PlayableMusic.library(Data(contentsOf: url))
    }

    func testSamplerStreamKeepsEveryStrikeWithinTheVoiceBudget() throws {
        for id in ["liszt_campanella", "moonlight_3", "moonlight_1", "chopin_noc_9_2"] {
            let p = ExpressiveRenderer.render(try music(id), style: .score)
            let sm = p.samplerMessages()
            XCTAssertFalse(sm.contains { $0.bytes[0] & 0xF0 == 0xB0 }, "\(id): pedal is played into note lengths, not CC64")
            var sounding = Set<UInt8>(), peak = 0, strikes = 0
            for x in sm {
                switch x.bytes[0] & 0xF0 {
                case 0x90: XCTAssertFalse(sounding.contains(x.bytes[1])); sounding.insert(x.bytes[1]); strikes += 1; peak = max(peak, sounding.count)
                case 0x80: XCTAssertTrue(sounding.contains(x.bytes[1])); sounding.remove(x.bytes[1])
                default: break
                }
            }
            XCTAssertLessThanOrEqual(peak, 40, id)
            XCTAssertEqual(strikes, p.midiMessages().filter { $0.bytes[0] & 0xF0 == 0x90 }.count, "\(id): no strike is lost")
            XCTAssertEqual(sm.map(\.sec), sm.map(\.sec).sorted())
        }
    }

    func testLongEncodedPedalHoldIsChangedWithTheHarmony() throws {
        let p = ExpressiveRenderer.render(try music("liszt_campanella"), style: .score)
        var downAt: Double?, longest = 0.0
        for e in p.pedals { if e.down { downAt = e.atSec } else if let d = downAt { longest = max(longest, e.atSec - d); downAt = nil } }
        XCTAssertLessThan(longest, 12, "no pedal held for half a minute")
    }
}
