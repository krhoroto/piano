import XCTest
@testable import MoonlightCore

final class TeacherTests: XCTestCase {
    func testEveryLessonPhraseGetsSpecificTips() throws {
        for id in ["moonlight_1", "moonlight_2", "moonlight_3"] {
            let s = try ScoreLibrary.loadBundled(id)
            for p in s.phrases {
                let t = TeacherCoach.tip(for: p, in: s)
                XCTAssertFalse(t.feel.isEmpty, p.id)
                XCTAssertFalse(t.technique.isEmpty, p.id)
                XCTAssertFalse(t.focus.isEmpty, p.id)
                XCTAssertTrue(t.section.contains("·"), "\(p.id) has a named section: \(t.section)")
            }
        }
    }

    func result(f1Recall: (tp: Int, fn: Int, fp: Int), tol: Double, ioi: Double = 0.05, sync: Double = 10, sd: Double = 8,
                mean: Double = 60, missed: [Int] = []) -> AttemptResult {
        let a = AttemptAnalysis(pitch: PitchMetrics(tp: f1Recall.tp, fn: f1Recall.fn, fp: f1Recall.fp),
                                timing: TimingMetrics(matchedGroups: 20, medianAbsOnsetErrorMs: 30, inToleranceRatio: tol, normalizedIOIError: ioi, worstGroup: 7),
                                handSync: HandSyncMetrics(groups: 5, medianAsyncMs: sync), meanVelocity: mean, velocitySD: sd,
                                missedGroups: missed, extraNoteCount: f1Recall.fp, alignmentConfidence: 0.9, confidenceLow: false,
                                judgmentWithheld: false, notes: [])
        let s = AttemptSummary(date: Date(), phraseID: "x", mode: .tempo, hand: .both, qpm: 80, f1: a.pitch.f1, rhythmInTolerance: tol,
                               extraNotes: f1Recall.fp, stopped: false, assistance: 0, comfort: nil, confidenceLow: false, worstGroup: 7, handSyncMs: sync, variant: "original")
        return AttemptResult(summary: s, analysis: a, prescription: .shortDiagnostic,
                             feedback: Feedback(good: "", issue: "", next: "", details: []), saved: true)
    }

    func testFeedbackNamesBarsAndPractice() throws {
        let ex = Exercise(id: "e", parentPhraseID: "p", protocolID: nil, hand: .both, groups: [], excludedNoteIDs: [], variant: "original")
        let bad = result(f1Recall: (30, 12, 4), tol: 0.6, sync: 70, sd: 22, mean: 80, missed: [3, 4, 9])
        let f = TeacherCoach.afterPlay(bad, exercise: ex, hand: .both, qpm: 80, targetQPM: 100, previous: [], expectsSoft: true,
                                       measureOfGroup: { $0 < 5 ? 12 : 13 })
        XCTAssertEqual(f.improve.count, 2)
        XCTAssertTrue(f.improve[0].contains("12·13마디"), f.improve[0])
        XCTAssertTrue(f.practiceNext.joined().contains("덩어리"))
        XCTAssertTrue(f.direction.contains("정확도"))
        let good = result(f1Recall: (50, 0, 0), tol: 0.95)
        let g = TeacherCoach.afterPlay(good, exercise: ex, hand: .both, qpm: 80, targetQPM: 100, previous: [], expectsSoft: false, measureOfGroup: { _ in 1 })
        XCTAssertTrue(g.praise.contains("완벽"))
        XCTAssertTrue(g.direction.contains("♩=84"), g.direction)
    }

    /// Seen on the iPad: a perfect follow-mode run on the screen keyboard got "too few notes to judge".
    func testFollowModeOnScreenKeyboardIsJudgedByNotes() throws {
        let ex = Exercise(id: "e", parentPhraseID: "p", protocolID: nil, hand: .right, groups: [], excludedNoteIDs: [], variant: "original")
        let a = AttemptAnalysis(pitch: PitchMetrics(tp: 48, fn: 0, fp: 0), timing: nil, handSync: nil, meanVelocity: 90, velocitySD: 0,
                                missedGroups: [], extraNoteCount: 0, alignmentConfidence: 1, confidenceLow: false,
                                judgmentWithheld: true, notes: [])
        let s = AttemptSummary(date: Date(), phraseID: "x", mode: .wait, hand: .right, qpm: 60, f1: 1, rhythmInTolerance: nil,
                               extraNotes: 0, stopped: false, assistance: 0, comfort: nil, confidenceLow: false, worstGroup: nil, handSyncMs: nil, variant: "original")
        let r = AttemptResult(summary: s, analysis: a, prescription: .shortDiagnostic, feedback: Feedback(good: "", issue: "", next: "", details: []), saved: false)
        let f = TeacherCoach.afterPlay(r, exercise: ex, hand: .right, qpm: 60, targetQPM: 56, previous: [], expectsSoft: true,
                                       touchInput: true, measureOfGroup: { _ in 1 })
        XCTAssertTrue(f.praise.contains("완벽"), f.praise)
        XCTAssertFalse(f.improve.joined().contains("너무 적었"), f.improve.joined())
        XCTAssertFalse(f.improve.joined().contains("크게 쳤"), "no loudness verdict from screen taps")
        XCTAssertTrue(f.direction.contains("양손"), f.direction)
    }
}
