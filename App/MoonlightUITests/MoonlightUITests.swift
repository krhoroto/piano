import XCTest

/// T13 (partial, automatable on Simulator): launch, onboarding without a piano, tabs, 1–2 taps to start.
/// Also captures screenshots of each main screen (kept as test attachments; CI exports them).
final class MoonlightUITests: XCTestCase {
    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// iPadOS 18 shows TabView as a floating top bar whose items are not under `tabBars`,
    /// so look the tab up as any button with that label.
    private func tab(_ app: XCUIApplication, _ label: String) -> XCUIElement {
        let inBar = app.tabBars.buttons[label]
        return inBar.exists ? inBar : app.buttons[label].firstMatch
    }

    func testOnboardingWithoutPianoAndStartLesson() {
        let app = XCUIApplication()
        app.launch()
        shot(app, "01-onboarding")
        if app.buttons["다음"].exists { app.buttons["다음"].tap() }
        if app.buttons["나중에 연결 (악보·시범만)"].waitForExistence(timeout: 3) {
            shot(app, "02-onboarding-connect")
            app.buttons["나중에 연결 (악보·시범만)"].tap()
        }
        if app.buttons["시작하기"].waitForExistence(timeout: 3) {
            shot(app, "03-onboarding-goal")
            app.buttons["시작하기"].tap()
        }
        let names = ["오늘": "04-today", "연주": "05-play", "성장": "06-growth", "라이브러리": "07-library"]
        for t in ["오늘", "연주", "성장", "라이브러리"] {
            let b = tab(app, t)
            XCTAssertTrue(b.waitForExistence(timeout: 5), t)
            b.tap()
            sleep(1)
            shot(app, names[t]!)
        }
        tab(app, "오늘").tap()
        XCTAssertTrue(app.buttons["오늘의 연습 시작"].waitForExistence(timeout: 5))
        app.buttons["오늘의 연습 시작"].tap()                   // 1 tap from home to the first task
        XCTAssertTrue(app.buttons["듣기"].waitForExistence(timeout: 5))
        sleep(1)
        shot(app, "08a-task-intro")                             // why / how / success criterion card
        let startIntro = app.buttons["시작"].firstMatch
        if startIntro.exists { startIntro.tap() }
        sleep(2)                                                // let the score web view render
        shot(app, "08-practice")
        XCTAssertTrue(app.buttons["양손"].isHittable, "hand picker must be on screen")
        XCTAssertTrue(app.buttons["듣기"].isHittable)
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        shot(app, "09-practice-landscape")
        XCTAssertTrue(app.buttons["양손"].isHittable, "hand picker must be on screen (landscape)")
    }
}
