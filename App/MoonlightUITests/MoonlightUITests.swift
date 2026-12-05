import XCTest

/// T13 (partial, automatable on Simulator): launch, onboarding without a piano, tabs, 1–2 taps to start.
final class MoonlightUITests: XCTestCase {
    func testOnboardingWithoutPianoAndStartLesson() {
        let app = XCUIApplication()
        app.launch()
        if app.buttons["다음"].exists { app.buttons["다음"].tap() }
        if app.buttons["나중에 연결 (악보·시범만)"].exists { app.buttons["나중에 연결 (악보·시범만)"].tap() }
        if app.buttons["시작하기"].exists { app.buttons["시작하기"].tap() }
        for t in ["오늘", "연주", "성장", "라이브러리"] { XCTAssertTrue(app.tabBars.buttons[t].exists, t) }
        app.tabBars.buttons["오늘"].tap()
        XCTAssertTrue(app.buttons["오늘의 연습 시작"].waitForExistence(timeout: 5))
        app.buttons["오늘의 연습 시작"].tap()                   // 1 tap from home to the first task
        XCTAssertTrue(app.buttons["듣기"].waitForExistence(timeout: 5))
    }
}
