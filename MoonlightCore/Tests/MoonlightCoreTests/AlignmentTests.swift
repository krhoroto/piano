import XCTest
@testable import MoonlightCore

func note(_ i: Int, _ onset: Rational, _ p: Int, hand: Hand? = .R, dur: Rational = Rational(1, 4), tie: Bool = false, grace: Bool = false) -> ScoreNote {
    ScoreNote(id: "n\(i)", measure: 1, onset: onset, duration: dur, pitch: p, hand: hand, grace: grace, tieContinuation: tie)
}

/// 16 sixteenth notes C-major scale fragment, 120 qpm → 0.125 s apart.
func scaleExercise(hand: HandSelection = .both) -> Exercise {
    let pitches = [60, 62, 64, 65, 67, 69, 71, 72, 71, 69, 67, 65, 64, 62, 60, 62]
    let ns = pitches.enumerated().map { note($0.offset, Rational($0.offset, 4), $0.element) }
    return ExerciseBuilder.build(notes: ns, phraseID: "t", hand: hand)
}

func performSim(_ ex: Exercise, qpm: Double, anchor: Double, skip: Set<Int> = [], extra: [(Double, Int)] = [], jitter: (Int) -> Double = { _ in 0 }) -> [PerformedNote] {
    var out: [PerformedNote] = []
    for g in ex.groups where !skip.contains(g.index) {
        for p in g.pitches { out.append(PerformedNote(time: anchor + g.onset.double * 60 / qpm + jitter(g.index), pitch: p)) }
    }
    out += extra.map { PerformedNote(time: $0.0, pitch: $0.1) }
    return out
}

/// T04: fast notes, repeats, deletions, insertions, chords — recovery after a miss.
final class AlignmentTests: XCTestCase {
    func testPerfectPerformance() {
        let ex = scaleExercise()
        let a = MetricsEngine.analyze(exercise: ex, performed: performSim(ex, qpm: 120, anchor: 1), qpm: 120, anchor: 1, mode: .tempo)
        XCTAssertEqual(a.pitch.tp, 16); XCTAssertEqual(a.pitch.fn, 0); XCTAssertEqual(a.pitch.fp, 0)
        XCTAssertEqual(a.pitch.f1!, 1, accuracy: 1e-9); XCTAssertEqual(a.timing!.inToleranceRatio!, 1, accuracy: 1e-9)
    }

    func testOneMissedNoteDoesNotCascade() {
        let ex = scaleExercise()
        let a = MetricsEngine.analyze(exercise: ex, performed: performSim(ex, qpm: 120, anchor: 1, skip: [3]), qpm: 120, anchor: 1, mode: .tempo)
        XCTAssertEqual(a.pitch.tp, 15); XCTAssertEqual(a.pitch.fn, 1); XCTAssertEqual(a.pitch.fp, 0)
        XCTAssertEqual(a.missedGroups, [3])
    }

    func testSubstitutionCountsAsFNplusFP() {
        let ex = scaleExercise()
        var perf = performSim(ex, qpm: 120, anchor: 1, skip: [5])
        perf.append(PerformedNote(time: 1 + 5 * 0.125, pitch: 70))   // wrong key
        let a = MetricsEngine.analyze(exercise: ex, performed: perf, qpm: 120, anchor: 1, mode: .tempo)
        XCTAssertEqual(a.pitch.tp, 15); XCTAssertEqual(a.pitch.fn, 1); XCTAssertEqual(a.pitch.fp, 1)
        XCTAssertEqual(a.pitch.f1!, 30.0 / 32.0, accuracy: 1e-9)
    }

    func testInsertionAndRepeatedNotesAreSeparateOnsets() {
        let ns = (0..<8).map { note($0, Rational($0, 4), 64) }   // same key repeated 8x
        let ex = ExerciseBuilder.build(notes: ns, phraseID: "rep", hand: .both)
        XCTAssertEqual(ex.groups.count, 8)
        var perf = performSim(ex, qpm: 100, anchor: 0, skip: [2, 6])
        perf.append(PerformedNote(time: 0.5, pitch: 66))
        let a = MetricsEngine.analyze(exercise: ex, performed: perf, qpm: 100, anchor: 0, mode: .tempo)
        XCTAssertEqual(a.pitch.tp, 6); XCTAssertEqual(a.pitch.fn, 2); XCTAssertEqual(a.pitch.fp, 1)
    }

    func testChordOrderInsideChordIsIgnored() {
        let ns = [note(0, .zero, 48, hand: .L), note(1, .zero, 64), note(2, .zero, 67), note(3, Rational(1), 60)]
        let ex = ExerciseBuilder.build(notes: ns, phraseID: "c", hand: .both)
        XCTAssertEqual(ex.groups.count, 2)
        let perf = [PerformedNote(time: 0.02, pitch: 67), PerformedNote(time: 0.0, pitch: 64), PerformedNote(time: 0.05, pitch: 48), PerformedNote(time: 0.5, pitch: 60)]
        let a = MetricsEngine.analyze(exercise: ex, performed: perf, qpm: 120, anchor: 0, mode: .tempo)
        XCTAssertEqual(a.pitch.tp, 4)
        XCTAssertNotNil(a.handSync)
    }

    func testSingleLateNoteIsTimingErrorNotCascade() {
        let ex = scaleExercise()
        let perf = performSim(ex, qpm: 120, anchor: 1, jitter: { $0 == 7 ? 0.09 : 0 })
        let a = MetricsEngine.analyze(exercise: ex, performed: perf, qpm: 120, anchor: 1, mode: .tempo)
        XCTAssertEqual(a.pitch.tp, 16)
        XCTAssertEqual(a.timing!.inToleranceRatio!, 15.0 / 16.0, accuracy: 1e-9)
        XCTAssertEqual(a.timing!.worstGroup, 7)
    }

    func testTiesNeverRequireRestrikeAndGraceExcluded() {
        let ns = [note(0, .zero, 60), note(1, Rational(1), 60, tie: true), note(2, Rational(2), 62, grace: true), note(3, Rational(2), 64)]
        let ex = ExerciseBuilder.build(notes: ns, phraseID: "t", hand: .both)
        XCTAssertEqual(ex.groups.map(\.pitches), [[60], [64]])
        XCTAssertEqual(ex.excludedNoteIDs, ["n2"])
    }

    func testSingleHandNeverRequiresOtherHandAndAmbiguousIsExcluded() {
        let ns = [note(0, .zero, 48, hand: .L), note(1, .zero, 64, hand: .R), note(2, Rational(1), 55, hand: nil)]
        let r = ExerciseBuilder.build(notes: ns, phraseID: "h", hand: .right)
        XCTAssertEqual(r.groups.flatMap(\.pitches), [64]); XCTAssertEqual(r.excludedNoteIDs, ["n2"])
        let l = ExerciseBuilder.build(notes: ns, phraseID: "h", hand: .left)
        XCTAssertEqual(l.groups.flatMap(\.pitches), [48])
    }

    func testLowConfidenceWhenAlmostNothingPlayed() {
        let ex = scaleExercise()
        let a = MetricsEngine.analyze(exercise: ex, performed: [PerformedNote(time: 1, pitch: 60)], qpm: 120, anchor: 1, mode: .tempo)
        XCTAssertTrue(a.confidenceLow)
    }

    func testExpressiveAssessmentDoesNotPenalizeRubato() {
        let ex = scaleExercise()
        // strong ritardando: each note 10% later than the previous IOI
        var t = 1.0; var perf: [PerformedNote] = []; var ioi = 0.125
        for g in ex.groups { perf.append(PerformedNote(time: t, pitch: g.pitches[0])); t += ioi; ioi *= 1.1 }
        let a = MetricsEngine.analyze(exercise: ex, performed: perf, qpm: 120, anchor: 1, mode: .assessmentExpressive)
        XCTAssertEqual(a.pitch.f1!, 1, accuracy: 1e-9)
        XCTAssertNil(a.timing)            // no rhythm score for expressive playing
        XCTAssertTrue(a.judgmentWithheld)
    }

    func testDemoEventsNeverBecomePerformance() {
        let evs = [MIDIEventRecord.noteOn(60, at: 0, origin: .demo), MIDIEventRecord.noteOn(62, at: 0.1, origin: .hardware)]
        XCTAssertEqual(PerformedNote.from(events: evs).map(\.pitch), [62])
    }

    /// T16 (synthetic part): 100 events/s for 60 s parsed and aligned without loss.
    func testSyntheticThroughput100EventsPerSecondFor60s() {
        var p = MIDI1StreamParser()
        var count = 0
        for i in 0..<3000 {   // 3000 note pairs = 6000 events over 60 s
            let pitch = UInt8(48 + i % 36)
            count += p.feed([0x90, pitch, 80], timestampNs: UInt64(i) * 20_000_000).count
            count += p.feed([0x80, pitch, 0], timestampNs: UInt64(i) * 20_000_000 + 10_000_000).count
        }
        XCTAssertEqual(count, 6000)
    }

    func testAlignmentPerformanceOnLongPhrase() {
        let ns = (0..<400).map { note($0, Rational($0, 4), 48 + ($0 * 7) % 36) }
        let ex = ExerciseBuilder.build(notes: ns, phraseID: "long", hand: .both)
        let perf = performSim(ex, qpm: 160, anchor: 0, skip: [10, 200])
        let start = Date()
        let a = MetricsEngine.analyze(exercise: ex, performed: perf, qpm: 160, anchor: 0, mode: .tempo)
        XCTAssertEqual(a.pitch.fn, 2)
        XCTAssertLessThan(Date().timeIntervalSince(start), 5)
    }
}

/// T05: mode-specific evaluation.
final class ModeTests: XCTestCase {
    func testWaitModeAdvancesOnFullChordWithoutTimeScore() {
        let ns = [note(0, .zero, 60), note(1, .zero, 64), note(2, Rational(1), 62)]
        let ex = ExerciseBuilder.build(notes: ns, phraseID: "w", hand: .both)
        var w = WaitModeTracker(exercise: ex)
        XCTAssertEqual(w.noteOn(64), .accepted)
        XCTAssertEqual(w.missingPitches, [60])
        XCTAssertEqual(w.noteOn(65), .extra)
        XCTAssertEqual(w.noteOn(60), .advanced)
        XCTAssertEqual(w.noteOn(62), .finished)
        XCTAssertEqual(w.pitchMetrics.tp, 3); XCTAssertEqual(w.pitchMetrics.fp, 1)
    }

    func testWaitHeldKeyIsNotReusedForNextGroup() {
        // same pitch in consecutive groups: holding the key from group 0 must not complete group 1
        let ns = [note(0, .zero, 60), note(1, Rational(1), 60)]
        var w = WaitModeTracker(exercise: ExerciseBuilder.build(notes: ns, phraseID: "w", hand: .both))
        XCTAssertEqual(w.noteOn(60), .advanced)
        XCTAssertFalse(w.isFinished)          // requires a fresh strike
        XCTAssertEqual(w.noteOn(60), .finished)
    }

    func testSessionFreeModeIsNotScoredAndDemoIgnored() {
        let clock = FakeClock(0)
        let ex = scaleExercise()
        let s = PracticeSessionCoordinator(exercise: ex, mode: .free, qpm: 120, clock: clock)
        s.prepare()
        s.handle(.noteOn(60, at: 0.0, origin: .demo)); XCTAssertEqual(s.state, .ready)
        s.handle(.noteOn(60, at: 0.1, origin: .hardware)); XCTAssertEqual(s.state, .playing)  // hands-free start
        s.finishPlaying()
        var st = PhraseState(phraseID: "t")
        let r = s.evaluate(phraseState: &st, now: Date())
        XCTAssertNil(r.summary.f1); XCTAssertEqual(r.prescription, .repeatSame)
        XCTAssertEqual(st.stage, .unlearned)
    }

    func testTempoSessionWithCountInScoresAgainstAnchor() {
        let clock = FakeClock(10)
        let ex = scaleExercise()
        let s = PracticeSessionCoordinator(exercise: ex, mode: .tempo, qpm: 120, beatsPerBar: 4, clock: clock)
        s.prepare(); s.startCountIn()
        XCTAssertEqual(s.state, .countIn); XCTAssertEqual(s.anchor!, 12, accuracy: 1e-9)   // 4 beats @120
        clock.advance(2)
        for p in performSim(ex, qpm: 120, anchor: 12) { s.handle(MIDIEventRecord.noteOn(p.pitch, at: p.time, origin: .hardware)) }
        s.finishPlaying()
        var st = PhraseState(phraseID: "t")
        let r = s.evaluate(phraseState: &st, now: Date())
        XCTAssertEqual(r.summary.f1!, 1, accuracy: 1e-9)
        XCTAssertTrue(r.summary.isCleanSuccess)
    }

    func testDisconnectedAttemptIsNeverScored() {
        let clock = FakeClock(0)
        let s = PracticeSessionCoordinator(exercise: scaleExercise(), mode: .tempo, qpm: 120, clock: clock)
        s.prepare(); s.startCountIn(); clock.advance(2); s.tick(); s.disconnect()
        var st = PhraseState(phraseID: "t")
        let r = s.evaluate(phraseState: &st, now: Date())
        XCTAssertFalse(r.saved); XCTAssertTrue(st.history.isEmpty)
        if case .withholdJudgment = r.prescription {} else { XCTFail("expected withhold") }
    }
}
