import XCTest
@testable import MoonlightCore

/// T10: streak / activity / freeze / dates.
final class HabitTests: XCTestCase {
    func session(_ id: String, _ day: String, _ active: Double, tz: String = "Asia/Seoul") -> SessionRecord {
        SessionRecord(id: id, startUTC: Date(), endUTC: Date(), localDate: day, timeZoneID: tz, activeSeconds: active, wallSeconds: active)
    }

    func testActivityCountsOnlyHardwarePlayingTime() {
        var a = ActivityTracker()
        for i in 0..<60 { a.ingest(.noteOn(60, at: Double(i) * 0.5, origin: .hardware)) }  // 29.5 s of playing
        a.ingest(.noteOn(60, at: 100, origin: .hardware))                                // 70 s gap → only tail credit
        for i in 0..<100 { a.ingest(.noteOn(60, at: 200 + Double(i) * 0.1, origin: .demo)) }  // demo ignored
        for i in 0..<100 { a.ingest(.noteOn(60, at: 300 + Double(i) * 0.1, origin: .test)) }  // virtual ignored
        XCTAssertEqual(a.activeSeconds, 29.5 + 2, accuracy: 1e-6)
        XCTAssertTrue(a.isIdle(now: 131)); XCTAssertFalse(a.isIdle(now: 110))
    }

    func testFiveMinutesCountsFifteenIsGoal() {
        var s = StreakState()
        s.add(session("a", "2026-12-01", 300)); s.add(session("b", "2026-12-02", 900)); s.add(session("c", "2026-12-03", 299))
        XCTAssertTrue(s.logs["2026-12-01"]!.countsAsPractice); XCTAssertFalse(s.logs["2026-12-01"]!.metGoal)
        XCTAssertTrue(s.logs["2026-12-02"]!.metGoal); XCTAssertFalse(s.logs["2026-12-03"]!.countsAsPractice)
    }

    func testFreezeSeparatedFromPracticeAndWeeklyLimitNoCarry() {
        var s = StreakState()
        // 2026-11-30 is a Monday
        s.add(session("1", "2026-11-30", 400)); s.add(session("2", "2026-12-02", 400)); s.add(session("3", "2026-12-04", 400))
        XCTAssertTrue(s.freeze("2026-12-01")); XCTAssertTrue(s.freeze("2026-12-03"))
        XCTAssertFalse(s.freeze("2026-12-05"))                      // 3rd in the same week refused
        XCTAssertFalse(s.freeze("2026-12-02"))                      // a practice day can't be frozen
        let c = s.current(today: "2026-12-04")
        XCTAssertEqual(c.days, 5); XCTAssertEqual(c.practiceDays, 3); XCTAssertEqual(c.frozenDays, 2)
        XCTAssertTrue(s.freeze("2026-12-08"))                       // next week: fresh allowance (no carry)
        XCTAssertEqual(s.freezesUsed(inWeekOf: "2026-12-09"), 1)
    }

    func testTodayNotYetPracticedDoesNotBreakStreak() {
        var s = StreakState(); s.add(session("1", "2026-12-04", 400))
        XCTAssertEqual(s.current(today: "2026-12-05").days, 1)
    }

    func testTimezoneChangeDoesNotDoubleCredit() {
        var s = StreakState()
        let x = session("same", "2026-12-04", 600)
        s.add(x); s.add(x)                                          // re-import / zone change replays
        XCTAssertEqual(s.logs["2026-12-04"]!.activeSeconds, 600)
        // local day computed in the zone at session start
        let t = ISO8601DateFormatter().date(from: "2026-12-04T16:30:00Z")!
        XCTAssertEqual(LocalDay.string(t, timeZone: TimeZone(identifier: "Asia/Seoul")!), "2026-12-05")
        XCTAssertEqual(LocalDay.string(t, timeZone: TimeZone(identifier: "America/Los_Angeles")!), "2026-12-04")
    }

    func testAutoFreezeUsesAllowanceOnly() {
        var s = StreakState(); s.add(session("1", "2026-11-30", 400))
        s.applyAutoFreeze(today: "2026-12-04")
        XCTAssertEqual(s.freezesUsed(inWeekOf: "2026-12-04"), 2)
        XCTAssertEqual(s.current(today: "2026-12-04").days, 0)      // 12-03 not protected → honest break
    }

    func testReminderPolicy() {
        var r = ReminderSettings(); XCTAssertFalse(r.shouldSchedule(todayMetMinimum: false))  // opt-in only
        r.enabled = true; r.hour = 20
        XCTAssertTrue(r.shouldSchedule(todayMetMinimum: false)); XCTAssertFalse(r.shouldSchedule(todayMetMinimum: true))
        r.hour = 23; XCTAssertFalse(r.shouldSchedule(todayMetMinimum: false))                  // quiet hours
    }
}

/// T12 / T17: backup, restore, delete, migration, SMF round trip.
final class PersistenceTests: XCTestCase {
    func sample() -> AppData {
        var d = AppData()
        var s = PhraseState(phraseID: "moonlight_2.p01"); s.stage = .slowStable; s.updatedAt = Date(timeIntervalSince1970: 1000)
        d.phraseStates[s.phraseID] = s
        d.streak.add(SessionRecord(id: "s1", startUTC: Date(timeIntervalSince1970: 0), endUTC: Date(timeIntervalSince1970: 900), localDate: "2026-12-01", timeZoneID: "Asia/Seoul", activeSeconds: 600, wallSeconds: 900))
        d.recordings = [Recording(id: "r1", date: Date(timeIntervalSince1970: 0), phraseID: nil, title: "첫날", events: [.noteOn(60, at: 0, origin: .hardware)])]
        return d
    }

    func testSHA256KnownVectors() {
        XCTAssertEqual(SHA256.hex(Data()), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        XCTAssertEqual(SHA256.hex(Data("abc".utf8)), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    func testExportRestoreRoundTripAndChecksum() throws {
        let data = try BackupService.export(sample())
        let back = try BackupService.decodeBundle(data)
        XCTAssertEqual(back.phraseStates["moonlight_2.p01"]?.stage, .slowStable)
        XCTAssertEqual(back.streak.logs["2026-12-01"]?.activeSeconds, 600)
        var obj = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        obj["payloadSHA256"] = String(repeating: "0", count: 64)
        XCTAssertThrowsError(try BackupService.decodeBundle(try JSONSerialization.data(withJSONObject: obj))) { XCTAssertEqual($0 as? PersistenceError, .checksumMismatch) }
        XCTAssertThrowsError(try BackupService.decodeBundle(Data("garbage".utf8)))
    }

    func testMergeWithoutDuplicateDays() throws {
        let a = sample(); var b = sample()
        b.streak.add(SessionRecord(id: "s2", startUTC: Date(), endUTC: Date(), localDate: "2026-12-01", timeZoneID: "Asia/Seoul", activeSeconds: 100, wallSeconds: 100))
        let m = BackupService.restore(b, into: a, overwrite: false)
        XCTAssertEqual(m.streak.logs["2026-12-01"]?.sessions.count, 2)
        XCTAssertEqual(m.streak.logs["2026-12-01"]?.activeSeconds, 700)
        XCTAssertEqual(m.recordings.count, 1)
    }

    func testStoreSaveLoadAndDelete() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ml-\(UUID().uuidString)/data.json")
        let store = JSONStore(url: url)
        try store.save(sample())
        XCTAssertEqual(try store.load().phraseStates.count, 1)
        try FileManager.default.removeItem(at: url)              // "delete all data"
        XCTAssertTrue(try store.load().phraseStates.isEmpty)
    }

    func testMigrationFromV1KeepsProgress() throws {
        let v1 = """
        {"schemaVersion":1,"onboardingDone":true,"phraseProgress":{"moonlight_2.p03":2},"settings":{"dailyMinutes":30},
         "streak":{"autoFreeze":true,"logs":{}}}
        """
        let d = try Migration.decode(Data(v1.utf8))
        XCTAssertEqual(d.schemaVersion, AppData.currentSchema)
        XCTAssertEqual(d.phraseStates["moonlight_2.p03"]?.stage, .slowStable)
        XCTAssertEqual(d.settings.dailyMinutes, 30); XCTAssertTrue(d.onboardingDone)
        XCTAssertThrowsError(try Migration.decode(Data(#"{"schemaVersion":99}"#.utf8)))
    }

    func testSMFRoundTrip() throws {
        let evs: [MIDIEventRecord] = [.noteOn(60, 90, at: 0, origin: .hardware), .cc(64, 127, at: 0.25, origin: .hardware),
                                      .noteOff(60, at: 0.5, origin: .hardware), .noteOn(64, 70, at: 1.0, origin: .hardware)]
        let back = try SMF.read(SMF.write(evs))
        XCTAssertEqual(back.count, 4)
        XCTAssertEqual(back.map(\.type), [.noteOn, .controlChange, .noteOff, .noteOn])
        XCTAssertEqual(back[3].seconds, 1.0, accuracy: 0.01)
        XCTAssertEqual(back[0].velocity, 90)
    }
}

/// T15 (automated part): bundled Moonlight content.
final class ContentTests: XCTestCase {
    func testAllThreeMovementsLoadWithAttributionAndVerification() throws {
        for id in ["moonlight_1", "moonlight_2", "moonlight_3"] {
            let s = try ScoreLibrary.loadBundled(id)
            XCTAssertEqual(s.license, "CC BY-SA 2.5")
            XCTAssertFalse(s.attribution.isEmpty)
            XCTAssertEqual(s.sourceSHA256.count, 64)
            XCTAssertGreaterThanOrEqual(Double(s.verification.verifiedMeasures) / Double(s.verification.totalMeasures), 0.85)
            // pending measures never produce lesson-eligible phrases
            let pending = Set(s.verification.pendingMeasures)
            for p in s.phrases where p.isLessonEligible {
                XCTAssertTrue(Set(p.measures[0]...p.measures[1]).isDisjoint(with: pending), p.id)
            }
            // note ids unique and stable-format
            XCTAssertEqual(Set(s.notes.map(\.id)).count, s.notes.count)
            // fingering only shown with provenance
            for n in s.notes where n.finger != nil { XCTAssertNotNil(n.fingerProvenance) }
        }
    }

    func testMovementLengths() throws {
        XCTAssertEqual(try ScoreLibrary.loadBundled("moonlight_1").measureCount, 69)
        XCTAssertEqual(try ScoreLibrary.loadBundled("moonlight_2").measureCount, 60)
        let m3 = try ScoreLibrary.loadBundled("moonlight_3")
        XCTAssertGreaterThanOrEqual(m3.measureCount, 200)
    }

    func testRealPhraseExerciseAndSelfPlayScoresPerfect() throws {
        let s = try ScoreLibrary.loadBundled("moonlight_2")
        let p = s.phrases.first { $0.id == "moonlight_2.p05" }!
        XCTAssertTrue(p.isLessonEligible)
        for hand in HandSelection.allCases {
            let ex = ExerciseBuilder.build(notes: s.notes(for: p), phraseID: p.id, hand: hand)
            XCTAssertGreaterThan(ex.groups.count, 3)
            let perf = performSim(ex, qpm: 100, anchor: 0)
            let a = MetricsEngine.analyze(exercise: ex, performed: perf, qpm: 100, anchor: 0, mode: .tempo)
            XCTAssertEqual(a.pitch.f1!, 1, accuracy: 1e-9, "\(hand)")
        }
        // demo playback tagged as demo, never counted
        let demo = DemoScheduler.events(for: s.notes(for: p), hand: .right, qpm: 100)
        XCTAssertTrue(demo.allSatisfy { $0.origin == .demo })
        XCTAssertTrue(PerformedNote.from(events: demo).isEmpty)
    }

    func testPerformanceSegmentsUnfoldRepeatsAndDaCapo() throws {
        let s = try ScoreLibrary.loadBundled("moonlight_2")
        XCTAssertEqual(s.performanceSegments.count, 8)
        XCTAssertEqual(s.performanceSegments.last!, [Rational(0), Rational(108)])
    }
}
