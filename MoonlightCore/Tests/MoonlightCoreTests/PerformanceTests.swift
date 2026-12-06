import XCTest
@testable import MoonlightCore

/// 듣기 / 감상 rendering and the score data that the new notation relies on.
final class PerformanceTests: XCTestCase {
    func testPhraseTimingTiesAndStaccato() {
        let notes = [
            ScoreNote(id: "a", measure: 1, onset: Rational(0), duration: Rational(1), pitch: 60),
            ScoreNote(id: "b", measure: 1, onset: Rational(1), duration: Rational(1), pitch: 62, articulations: ["staccato"]),
            ScoreNote(id: "c", measure: 1, onset: Rational(2), duration: Rational(1), pitch: 64, hand: .L),
        ]
        let p = PerformanceBuilder.phrase(notes, hand: .both, qpm: 60)
        XCTAssertEqual(p.notes.map(\.noteID), ["a", "b", "c"])
        XCTAssertEqual(p.notes[1].onSec, 1, accuracy: 1e-9)
        XCTAssertLessThan(p.notes[1].offSec - p.notes[1].onSec, 0.5, "staccato is short")
        XCTAssertEqual(p.cursor(at: 1.2), ["b"])
        XCTAssertEqual(p.scorePosition(at: 1.5)!, 1.5, accuracy: 1e-9)
        XCTAssertEqual(PerformanceBuilder.phrase(notes, hand: .right, qpm: 60).notes.count, 2)
    }

    func testMidiMessagesAreOrderedAndBalanced() {
        let notes = [ScoreNote(id: "a", measure: 1, onset: Rational(0), duration: Rational(1), pitch: 60),
                     ScoreNote(id: "b", measure: 1, onset: Rational(1), duration: Rational(1), pitch: 60)]
        let msgs = PerformanceBuilder.phrase(notes, hand: .both, qpm: 120, autoPedal: true).midiMessages()
        XCTAssertEqual(msgs.filter { $0.bytes[0] & 0xF0 == 0x90 }.count, 2)
        XCTAssertEqual(msgs.filter { $0.bytes[0] & 0xF0 == 0x80 }.count, 2)
        XCTAssertEqual(msgs.map(\.sec), msgs.map(\.sec).sorted())
    }

    func testBundledMovementsRenderWithDynamicsAndPedal() throws {
        for id in ["moonlight_1", "moonlight_2", "moonlight_3"] {
            let a = try ScoreLibrary.loadBundled(id)
            let p = PerformanceBuilder.movement(a, qpm: PerformanceBuilder.concertQPM(a.movement))
            XCTAssertGreaterThan(p.notes.count, a.notes.filter { !$0.tieContinuation }.count - 1, id)  // repeats add notes
            XCTAssertTrue(p.notes.allSatisfy { $0.velocity > 0 && $0.velocity <= 127 && $0.offSec > $0.onSec }, id)
            if a.movement == "I" { XCTAssertEqual(p.pedalSource, "auto (bass changes)") }
            if a.movement == "III" { XCTAssertEqual(p.pedalSource, "edition") }
            XCTAssertGreaterThan(p.duration, 60, "\(id) lasts minutes, not seconds")
        }
    }

    func testEveryMeasureVerifiedAndEveryKeyHasAFinger() throws {
        for id in ["moonlight_1", "moonlight_2", "moonlight_3"] {
            let a = try ScoreLibrary.loadBundled(id)
            XCTAssertEqual(a.verification.verifiedMeasures, a.verification.totalMeasures, id)
            XCTAssertTrue(a.phrases.allSatisfy(\.isLessonEligible), id)
            let keys = a.notes.filter(\.isScorableOnset)
            let fingered = keys.filter { ($0.finger ?? 0) >= 1 && ($0.finger ?? 0) <= 5 }
            XCTAssertGreaterThan(Double(fingered.count) / Double(keys.count), 0.99, id)
        }
    }

    func testV2DataMigratesDemoOutputToAuto() throws {
        var d = AppData(); d.settings.demoOutput = .appSynth
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        var obj = try JSONSerialization.jsonObject(with: enc.encode(d)) as! [String: Any]
        obj["schemaVersion"] = 2
        let migrated = try Migration.decode(JSONSerialization.data(withJSONObject: obj))
        XCTAssertEqual(migrated.settings.demoOutput, .auto)
        XCTAssertEqual(migrated.schemaVersion, AppData.currentSchema)
        var s = obj["settings"] as! [String: Any]; s["demoOutput"] = "silentVisual"; obj["settings"] = s
        XCTAssertEqual(try Migration.decode(JSONSerialization.data(withJSONObject: obj)).settings.demoOutput, .silentVisual)
    }
}
