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
    private func playHighlightedKeys(max: Int = 80, midShot: String? = nil) {
        let targets = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'key-' AND value BEGINSWITH 'target'"))
        for i in 0..<max {
            if app.buttons["다시"].exists { return }
            let k = targets.firstMatch
            guard k.waitForExistence(timeout: 2) else { return }
            k.tap()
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
        if app.buttons["멈춤"].exists { app.buttons["멈춤"].tap() }
        tap("다음 단계")
        sleep(1); shot("08-step-play")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "key-60").firstMatch.exists ||
                      app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'key-'")).count > 10,
                      "keyboard must be visible for a beginner")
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
        if app.buttons["일시정지"].exists { app.buttons["일시정지"].tap() }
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

        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2); shot("16-practice-landscape")
        XCTAssertTrue(app.buttons["듣기"].isHittable, "Listen must be visible in landscape")
        XCUIDevice.shared.orientation = .portrait
        sleep(1)
        app.buttons["연습 나가기"].tap()

        // Other tabs
        tab("성장"); sleep(1); shot("17-growth")
        tab("라이브러리"); sleep(1); shot("18-library")
        tab("오늘"); sleep(1)
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2); shot("19-home-landscape")
        XCUIDevice.shared.orientation = .portrait
    }
}
