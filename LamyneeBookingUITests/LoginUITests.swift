import XCTest

final class LoginUITests: XCTestCase {
    func testLoginShowsNativeSignInAndCanExpandDeveloperForm() {
        let app = XCUIApplication()
        app.launchArguments = ["-lamynee_session_email", "", "-lamynee_app_language", "en", "--disable-local-dev"]
        app.launch()
        XCTAssertTrue(app.buttons["Continue with Google"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Welcome Back"].exists)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        let developer = app.buttons["Show Local Developer Bypass"]
        if !developer.isHittable { app.swipeUp() }
        XCTAssertTrue(developer.exists)
        developer.tap()
        app.swipeUp()
        XCTAssertTrue(app.textFields["Developer Email"].exists)
        XCTAssertTrue(app.secureTextFields["Password"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Login — expanded form"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
