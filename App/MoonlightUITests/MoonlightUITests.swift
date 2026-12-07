import XCTest

/// Beginner walkthrough used for the usability review. Runs from a clean install (-uitest) with no piano,
/// plays a hands-separate step on the on-screen keyboard, and saves a screenshot of every screen state.
final class MoonlightUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest"]
        XCUIDevice.shared.orientation = .portrait
    }

    /// Taps a button that may vanish on its own (a stop/pause button when playback ends) by its last
    /// frame, so a race with the app does not fail the walkthrough.
    private func softTap(_ label: String) {
        let b = app.buttons[label]
        guard b.exists else { return }
        let f = b.frame
        guard f.minX.isFinite, f.minY.isFinite, f.width > 0 else { return }
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY)).tap()
    }
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    @discardableResult
    private func tap(_ label: String, timeout: TimeInterval = 5) -> Bool {
        let b = app.buttons[label].firstMatch
        guard b.waitForExistence(timeout: timeout) else { XCTFail("missing button \(label)"); return false }
        XCTAssertTrue(b.isHittable, "\(label) must be on screen")
        b.tap()
        return true
    }

    private func tab(_ label: String) {
        let inBar = app.tabBars.buttons[label]
        (inBar.exists ? inBar : app.buttons[label].firstMatch).tap()
    }

    /// Tap the highlighted keys until the attempt finishes (feedback sheet appears).
    private func playHighlightedKeys(max: Int = 200, midShot: String? = nil) {
        let targets = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'key-' AND value BEGINSWITH 'target'"))
        for i in 0..<max {
            // the feedback sheet can take a moment on a slow simulator: once anything covers the practice
            // screen (the bottom bar stops being hittable), stop tapping keys, or a tap lands on the sheet's 다음
            if app.buttons["다시"].exists { return }
            if i > 0 && !app.buttons["옵션"].isHittable { _ = app.buttons["다시"].waitForExistence(timeout: 5); return }
            let k = targets.firstMatch
            guard k.waitForExistence(timeout: 2) else { return }
            // tap by coordinate: a black key's narrow AX frame overlaps the white keys, and the
            // element-tap's "scroll to visible" fails on it (kAXErrorCannotComplete). A black key is
            // tapped near its top: lower down, its frame lies over the neighbouring white keys.
            let midi = Int(k.identifier.dropFirst(4)) ?? 60
            let black = [1, 3, 6, 8, 10].contains(midi % 12)
            k.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: black ? 0.3 : 0.75)).tap()
            if app.buttons["다시"].waitForExistence(timeout: 1.5) { return }
            if i == 2, let n = midShot { shot(n) }
        }
    }

    func testBeginnerWalkthrough() {
        app.launch()
        // Onboarding
        XCTAssertTrue(app.buttons["시작하기"].waitForExistence(timeout: 10))
        shot("01-onboarding-welcome")
        tap("시작하기")
        shot("02-onboarding-sound")
        tap("잘 들려요")
        shot("03-onboarding-connect")
        tap("피아노 없이 먼저 둘러보기")
        shot("04-onboarding-goal")
        tap("첫 레슨 보러 가기")

        // Home
        XCTAssertTrue(app.buttons["레슨 시작"].waitForExistence(timeout: 5))
        sleep(1); shot("05-home")
        tap("레슨 시작")

        // Lesson task 1: intro card → listen step → play step
        XCTAssertTrue(app.buttons["먼저 듣기"].waitForExistence(timeout: 5))
        sleep(2); shot("06-task-intro")
        tap("시작하기")
        sleep(2); shot("07-step-listen")
        XCTAssertTrue(app.buttons["듣기"].isHittable, "Listen must be visible")
        tap("듣기")
        sleep(3); shot("07b-listen-playing")
        // ("다음 단계" stops the demo itself; tapping 멈춤 raced the demo ending on the slow simulator)
        tap("다음 단계")
        sleep(1); shot("08-step-play")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "key-60").firstMatch.exists ||
                      app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'key-'")).count > 10,
                      "keyboard must be visible for a beginner")
        // teacher's tips popup, then a tapped marking's explanation
        let tips = app.buttons.matching(identifier: "teacher-tips").firstMatch
        if tips.waitForExistence(timeout: 3) {
            tips.tap(); sleep(1); shot("08b-teacher-tips")
            softTap("팁 닫기")
        } else { XCTFail("teacher tips button missing") }
        let web = app.webViews.firstMatch
        if web.exists {
            web.coordinate(withNormalizedOffset: CGVector(dx: 0.14, dy: 0.03)).tap()
            sleep(1); shot("08c-marking-explained")
            softTap("설명 닫기")
        }
        tap("옵션")
        sleep(1); shot("09-options")
        app.buttons["완료"].firstMatch.tap()
        app.buttons["연습 나가기"].tap()
        sleep(1); shot("10-session-summary")
        tap("완료")

        // Play tab → pick a phrase → hands-separate learning on the on-screen keyboard
        tab("연주")
        sleep(1); shot("11-play-list")
        // 감상: whole movement, score follows
        let concertRow = app.buttons.matching(identifier: "concert-row").firstMatch
        XCTAssertTrue(concertRow.waitForExistence(timeout: 5), "listening entry must be on the play tab")
        concertRow.tap()
        XCTAssertTrue(app.buttons["재생"].waitForExistence(timeout: 5))
        sleep(2); shot("11b-concert")
        tap("재생")
        sleep(6); shot("11c-concert-playing")
        softTap("일시정지")
        tap("감상 닫기")
        let row = app.buttons.matching(identifier: "phrase-row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "an open phrase must be listed")
        row.tap()
        XCTAssertTrue(app.buttons["다음 단계"].waitForExistence(timeout: 5))
        sleep(2)
        tap("다음 단계")
        sleep(1); shot("12-right-hand-ready")
        playHighlightedKeys(midShot: "13-right-hand-playing")
        XCTAssertTrue(app.buttons["다시"].waitForExistence(timeout: 5), "feedback should appear after playing all keys")
        sleep(1); shot("14-feedback")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '다음'")).firstMatch.tap()
        sleep(1); shot("15-left-hand-ready")
        // one tap switches hands (bottom bar)
        let both = app.buttons.matching(identifier: "hand-both").firstMatch
        XCTAssertTrue(both.waitForExistence(timeout: 3), "the hand switch must be on the bottom bar")
        both.tap(); sleep(1)
        XCTAssertTrue(both.isSelected, "one tap must select both hands")
        shot("15b-hand-switch-both")

        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2); shot("16-practice-landscape")
        XCTAssertTrue(app.buttons["듣기"].isHittable, "Listen must be visible in landscape")
        XCUIDevice.shared.orientation = .portrait
        sleep(1)
        app.buttons["연습 나가기"].tap()

        // 감상 tab: library, a nocturne in a pianist style, auto-advance
        tab("감상"); sleep(2); shot("17a-listen-tab")
        let noc = app.buttons.matching(identifier: "listen-chopin_noc_9_2").firstMatch
        if !(noc.exists && noc.isHittable) {
            app.buttons.matching(identifier: "library-toggle").firstMatch.tap(); sleep(1); shot("17b-listen-list")
            // 60+ pieces: find it with the search field
            let search = app.textFields.matching(identifier: "library-search").firstMatch
            if search.waitForExistence(timeout: 3) { search.tap(); search.typeText("녹턴 9-2"); sleep(1); shot("17b2-listen-search") }
        }
        if noc.waitForExistence(timeout: 3) { noc.tap() } else { XCTFail("nocturne missing from the library") }
        sleep(5); shot("17c-listen-playing")
        let styleMenu = app.buttons.matching(identifier: "style-menu").firstMatch
        if styleMenu.exists {
            styleMenu.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); sleep(1); shot("17d-style-menu")
            let kissin = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '키신'")).firstMatch
            // menu rows can report no hit point; tap Kissin's row by its place in the portrait menu
            // (a menu row can report exists/hittable yet have an infinite frame, so tap by coordinate then)
            let kf = kissin.exists ? kissin.frame : .null
            if kf.minX.isFinite && kf.minY.isFinite && kf.width > 0 {
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: kf.midX, dy: kf.midY)).tap()
            } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.77, dy: 0.285)).tap() }
            sleep(3); shot("17e-listen-kissin")
        }
        softTap("일시정지")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2); shot("17f-listen-landscape")
        XCUIDevice.shared.orientation = .portrait
        sleep(1)

        // Debussy Rêverie (our own transcription): find it, let it play, check the credits sheet
        softTap("일시정지")
        let rev = app.buttons.matching(identifier: "listen-debussy_reverie").firstMatch
        if !(rev.exists && rev.isHittable) {
            app.buttons.matching(identifier: "library-toggle").firstMatch.tap(); sleep(1)
            softTap("검색어 지우기")
            let search = app.textFields.matching(identifier: "library-search").firstMatch
            if search.waitForExistence(timeout: 3) { search.tap(); search.typeText("꿈"); sleep(1); shot("17g-reverie-search") }
        }
        if rev.waitForExistence(timeout: 3) { rev.tap(); sleep(6); shot("17h-reverie-playing") } else { XCTFail("Rêverie missing from the library") }
        let info = app.buttons["곡 정보와 악보 출처"]
        if info.exists && info.isHittable { info.tap(); sleep(1); shot("17i-reverie-info"); softTap("닫기") }
        softTap("일시정지")
        sleep(1)

        // Other tabs
        tab("성장"); sleep(1); shot("17-growth")
        tab("라이브러리"); sleep(1); shot("18-library")
        tab("오늘"); sleep(1)
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2); shot("19-home-landscape")
        XCUIDevice.shared.orientation = .portrait
    }
}
