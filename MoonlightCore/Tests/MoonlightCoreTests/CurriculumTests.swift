import XCTest
@testable import MoonlightCore

func attempt(f1: Double?, rhythm: Double? = 0.95, qpm: Double = 80, mode: PracticeMode = .tempo, hand: HandSelection = .both,
             comfort: Comfort? = .comfortable, proto: String? = nil, worst: Int? = nil, date: Date = Date(), assistance: Int = 0) -> AttemptSummary {
    AttemptSummary(date: date, phraseID: "p", protocolID: proto, mode: mode, hand: hand, qpm: qpm, f1: f1, rhythmInTolerance: rhythm,
                   assistance: assistance, comfort: comfort, worstGroup: worst)
}

/// T07: automatic prescription.
final class RuleEngineTests: XCTestCase {
    func ctx(_ a: AttemptSummary, _ s: PhraseState = PhraseState(phraseID: "p")) -> RuleContext {
        var s = s; if s.history.isEmpty { s.history = [attempt(f1: 0.5)] }
        return RuleContext(attempt: a, state: s)
    }

    func testPainStopsEverything() { XCTAssertEqual(RuleEngine.prescribe(ctx(attempt(f1: 1, comfort: .pain))), .stopForPain) }
    func testFatigueStopsSpeedWork() { XCTAssertEqual(RuleEngine.prescribe(ctx(attempt(f1: 1, comfort: .fatigued))), .restAndStopSpeedWork) }

    func testLowConfidenceWithholds() {
        var a = attempt(f1: 0.2); a.confidenceLow = true
        if case .withholdJudgment = RuleEngine.prescribe(ctx(a)) {} else { XCTFail() }
    }

    func testDifferentFailureTypesGetDifferentPrescriptions() {
        let lowPitchBoth = RuleEngine.prescribe(ctx(attempt(f1: 0.7, hand: .both)))
        let lowPitchOneHand = RuleEngine.prescribe(ctx(attempt(f1: 0.7, hand: .right)))
        let rhythmOnly = RuleEngine.prescribe(ctx(attempt(f1: 0.95, rhythm: 0.6, hand: .right)))
        var sepOK = ctx(attempt(f1: 0.7, hand: .both)); sepOK.handsSeparateRecentlyOK = true
        XCTAssertEqual(lowPitchBoth.protocolID, "P08")
        if case .slowDown(let q, "P01") = lowPitchOneHand { XCTAssertLessThan(q, 80) } else { XCTFail("\(lowPitchOneHand)") }
        XCTAssertEqual(rhythmOnly.protocolID, "P05")
        XCTAssertEqual(RuleEngine.prescribe(sepOK).protocolID, "P09")
        var conn = ctx(attempt(f1: 0.7, hand: .right)); conn.isConnectionPhrase = true
        XCTAssertEqual(RuleEngine.prescribe(conn).protocolID, "P03")
    }

    func testRepeatedErrorLocationLeadsToSpotPractice() {
        var s = PhraseState(phraseID: "p")
        s.history = [attempt(f1: 0.8, hand: .right, worst: 4), attempt(f1: 0.8, hand: .right, worst: 4)]
        XCTAssertEqual(RuleEngine.prescribe(RuleContext(attempt: attempt(f1: 0.95, rhythm: 0.5, hand: .right, worst: 4), state: s)).protocolID, "P15")
    }

    func testThreeFailuresOfSameProtocolSwitchMethod() {
        var s = PhraseState(phraseID: "p"); s.history = [attempt(f1: 0.5)]
        s.protocolFailures["P01"] = 2
        let rx = RuleEngine.prescribe(RuleContext(attempt: attempt(f1: 0.6, hand: .right, proto: "P01"), state: s))
        if case .switchMethod(let from, let to, _) = rx { XCTAssertEqual(from, "P01"); XCTAssertEqual(to, "P02") } else { XCTFail("\(rx)") }
        var c = RuleContext(attempt: attempt(f1: 0.6, hand: .right, proto: "P05"), state: PhraseState(phraseID: "p"))
        c.state.history = [attempt(f1: 0.5)]; c.secondsWithoutImprovement = 130
        if case .switchMethod = RuleEngine.prescribe(c) {} else { XCTFail() }
    }

    func testTempoUpOnlyAfterTwoCleanAndChangesOneDimension() {
        var s = PhraseState(phraseID: "p"); s.history = [attempt(f1: 1)]
        s.consecutiveCleanAtCurrentTempo = 0
        XCTAssertEqual(RuleEngine.prescribe(RuleContext(attempt: attempt(f1: 1), state: s)), .repeatSame)
        s.consecutiveCleanAtCurrentTempo = 1
        if case .tempoUp(let q) = RuleEngine.prescribe(RuleContext(attempt: attempt(f1: 1, qpm: 100), state: s)) {
            XCTAssertGreaterThanOrEqual(q / 100, 1.02); XCTAssertLessThanOrEqual(q / 100, 1.05)
        } else { XCTFail() }
    }

    func testFastTempoNeedsComfortConfirmationAndNeverExceedsTarget() {
        var s = PhraseState(phraseID: "p"); s.history = [attempt(f1: 1)]; s.consecutiveCleanAtCurrentTempo = 1
        var c = RuleContext(attempt: attempt(f1: 1, qpm: 90), state: s); c.targetQPM = 100
        XCTAssertEqual(RuleEngine.prescribe(c), .speedPlateau(protocolID: "P07", needsComfortCheck: true))
        c.userConfirmedComfortable = true
        if case .tempoUp(let q) = RuleEngine.prescribe(c) { XCTAssertLessThanOrEqual(q, 100) } else { XCTFail() }
        c.attempt = attempt(f1: 1, qpm: 100)
        XCTAssertNotEqual(RuleEngine.prescribe(c), .tempoUp(newQPM: 102))
    }

    func testNoComfortAnswerIsNotAssumedComfortable() {
        XCTAssertFalse(attempt(f1: 1, comfort: .noResponse).isCleanSuccess)
        XCTAssertTrue(attempt(f1: 1, comfort: nil).isCleanSuccess)   // question not asked for this task
    }

    func testAll25ProtocolsLoadedAndHaveSupportStatus() throws {
        let ps = try ProtocolCatalog.loadBundled()
        XCTAssertEqual(ps.count, 25)
        let skills = Set(try ProtocolCatalog.loadSkills().map(\.id))
        for p in ps {
            XCTAssertNotNil(ProtocolCatalog.support[p.id], p.id)
            XCTAssertFalse(p.camera_required)
            for s in p.target_skill_ids { XCTAssertTrue(skills.contains(s), "\(p.id) \(s)") }
            if let f = p.fallback_protocol_id { XCTAssertTrue(ps.contains { $0.id == f }) }
        }
    }
}

/// T08: mastery / review.
final class MasteryTests: XCTestCase {
    var cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Seoul")!; return c }()
    func day(_ d: Int, _ h: Int = 20) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h))! }

    func testSameDaySuccessIsNotLongTermAndReviewScheduled() {
        var s = PhraseState(phraseID: "p")
        MasteryEngine.record(attempt(f1: 1, date: day(5)), into: &s, now: day(5), calendar: cal, target: 80)
        MasteryEngine.record(attempt(f1: 1, date: day(5)), into: &s, now: day(5, 21), calendar: cal, target: 80)
        XCTAssertEqual(s.stage, .targetTempo)
        XCTAssertNotEqual(s.stage, .longTerm)
        XCTAssertEqual(s.retention, "unknown")
        XCTAssertNil(s.stableQPM)                       // stable speed needs a later-day reproduction
        XCTAssertEqual(s.reviewDue, cal.startOfDay(for: day(6)))
        XCTAssertTrue(MasteryEngine.isDue(s, now: day(6, 9)))
        // next day hint-free success → retained, next interval 3 days
        MasteryEngine.record(attempt(f1: 1, date: day(6)), into: &s, now: day(6), calendar: cal, target: 80)
        XCTAssertEqual(s.retention, "retained"); XCTAssertEqual(s.stableQPM, 80)
        XCTAssertEqual(s.reviewDue, cal.startOfDay(for: day(9)))
        // a week later → long-term
        MasteryEngine.record(attempt(f1: 1, date: day(12)), into: &s, now: day(12), calendar: cal, target: 80)
        XCTAssertEqual(s.stage, .longTerm)
    }

    func testFailedReviewResetsToOneDay() {
        var s = PhraseState(phraseID: "p")
        for h in [20, 21] { MasteryEngine.record(attempt(f1: 1), into: &s, now: day(5, h), calendar: cal) }
        MasteryEngine.record(attempt(f1: 0.6), into: &s, now: day(7), calendar: cal)
        XCTAssertEqual(s.retention, "lapsed"); XCTAssertEqual(s.reviewDue, cal.startOfDay(for: day(8)))
    }

    func testUnknownUntilEvidenceAndStaleAfterBreak() {
        var s = PhraseState(phraseID: "p")
        XCTAssertEqual(s.stage, .unlearned); XCTAssertEqual(s.retention, "unknown")
        MasteryEngine.record(attempt(f1: 1), into: &s, now: day(1), calendar: cal)
        MasteryEngine.record(attempt(f1: 1), into: &s, now: day(1, 21), calendar: cal)
        MasteryEngine.markStaleIfNeeded(&s, now: day(28), calendar: cal)
        XCTAssertEqual(s.retention, "stale"); XCTAssertGreaterThan(s.stage, .unlearned)   // not deleted
    }

    func testLowConfidenceAttemptDoesNotChangeMastery() {
        var s = PhraseState(phraseID: "p"); var a = attempt(f1: 1); a.confidenceLow = true
        MasteryEngine.record(a, into: &s, now: day(1), calendar: cal)
        XCTAssertEqual(s.stage, .unlearned)
    }
}

/// T09: 5/15/30/60 minute plans on the real (verified) Moonlight phrases.
final class PlannerTests: XCTestCase {
    func phrases() throws -> [Phrase] { try ["moonlight_1", "moonlight_2", "moonlight_3"].flatMap { try ScoreLibrary.loadBundled($0).phrases } }

    func testBudgetsAndTechniqueIncluded() throws {
        let ps = try phrases()
        for m in [5, 15, 30, 60] {
            let plan = LessonPlanner.plan(PlannerInput(minutes: m, now: Date(), localDay: "2026-12-05", phrases: ps, states: [:]))
            XCTAssertLessThanOrEqual(plan.totalSeconds, m * 60, "\(m)")
            XCTAssertTrue(plan.tasks.contains { $0.slot == .technique && $0.phraseID?.hasPrefix("moonlight_3") == true }, "III technique missing for \(m)")
            XCTAssertTrue(plan.tasks.contains { $0.slot == .free && $0.mode == .free })
            XCTAssertLessThanOrEqual(plan.tasks.filter(\.isNew).count, m >= 15 ? 2 : 1)
            for t in plan.tasks { if let p = t.phraseID { XCTAssertTrue(ps.first { $0.id == p }!.isLessonEligible, "pending phrase in plan") } }
        }
        XCTAssertEqual(TimeBudget.forMinutes(15).total, 15 * 60)
        XCTAssertEqual(TimeBudget.forMinutes(5).total, 5 * 60)
        XCTAssertEqual(TimeBudget.forMinutes(30).total, 30 * 60)
        XCTAssertEqual(TimeBudget.forMinutes(60).total, 60 * 60)
    }

    func testPainGivesRestPlanAndFatigueDropsSpeedWork() throws {
        var inp = PlannerInput(minutes: 15, now: Date(), localDay: "2026-12-05", phrases: try phrases(), states: [:])
        inp.reportedPain = true
        let rest = LessonPlanner.plan(inp)
        XCTAssertTrue(rest.restSuggested); XCTAssertEqual(rest.tasks.count, 1); XCTAssertEqual(rest.tasks[0].mode, .free)
        inp.reportedPain = false; inp.fatigue = true
        XCTAssertFalse(LessonPlanner.plan(inp).tasks.contains { $0.slot == .technique && $0.phraseID != nil })
    }

    func testDueReviewComesFirst() throws {
        let ps = try phrases()
        let target = ps.first { $0.scoreID == "moonlight_2" && $0.isLessonEligible }!
        var st = PhraseState(phraseID: target.id); st.stage = .slowStable; st.reviewDue = Date(timeIntervalSinceNow: -3600)
        let plan = LessonPlanner.plan(PlannerInput(minutes: 15, now: Date(), localDay: "2026-12-05", phrases: ps, states: [target.id: st]))
        XCTAssertEqual(plan.tasks.first?.phraseID, target.id); XCTAssertEqual(plan.tasks.first?.protocolID, "P14")
    }
}

final class LearningPresentationTests: XCTestCase {
    func testBeginnerAlwaysSeesKeyboard() {
        XCTAssertEqual(HintPolicy.level(stage: .unlearned, mode: .free, protocolID: "P21", learned: false), 2)
        XCTAssertEqual(HintPolicy.level(stage: .unlearned, mode: .assessment, protocolID: nil, learned: false), 2)
    }
    func testHintsFadeWithMastery() {
        XCTAssertEqual(HintPolicy.level(stage: .slowStable, mode: .wait, protocolID: "P01"), 2)
        XCTAssertEqual(HintPolicy.level(stage: .speedBuilding, mode: .tempo, protocolID: "P07"), 1)
        XCTAssertEqual(HintPolicy.level(stage: .targetTempo, mode: .tempo, protocolID: "P16"), 0)
    }
    func testRetrievalHidesHintsOnceLearned() {
        XCTAssertEqual(HintPolicy.level(stage: .slowStable, mode: .wait, protocolID: "P14", learned: true), 0)
        XCTAssertEqual(HintPolicy.level(stage: .slowStable, mode: .assessment, protocolID: nil, learned: true), 0)
    }
    func testEveryBundledProtocolHasAPrinciple() throws {
        for p in try ProtocolCatalog.loadBundled() { XCTAssertNotNil(LearningPrinciple.info(p.id), p.id) }
    }
}

final class LessonStepTests: XCTestCase {
    func testNewPhraseIsListenThenHandsSeparatelyThenTogether() {
        let s = LessonStepPlanner.steps(protocolID: "P01", mode: .wait, hand: .both, isNew: true, learned: false)
        XCTAssertEqual(s.map(\.titleKo), ["듣기", "오른손", "왼손", "양손"])
        XCTAssertEqual(s.first?.kind, .listen)
    }
    func testLearnedReviewIsUnaidedRecall() {
        let s = LessonStepPlanner.steps(protocolID: "P14", mode: .assessment, hand: .both, isNew: false, learned: true)
        XCTAssertEqual(s.count, 1); XCTAssertEqual(s[0].mode, .assessment)
    }
    func testFirstTimeCheckIsGuidedFollowAlong() {
        let s = LessonStepPlanner.steps(protocolID: "P21", mode: .free, hand: .both, isNew: false, learned: false)
        XCTAssertEqual(s.map(\.kind), [.listen, .play]); XCTAssertEqual(s.last?.mode, .wait)
    }
}
