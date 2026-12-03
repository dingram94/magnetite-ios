import XCTest

/// The sheet of the tabs over a page, on a phone. Needs no sync chain, only
/// the web.
final class SheetTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad)
        app = XCUIApplication()
        app.launch()
    }

    /// A pull on the list syncs and leaves the sheet up; its header, dragged
    /// down, takes it away.
    func testTheSheetGoesByItsHeaderNotByItsList() {
        app.open(URL(string: "https://example.org/")!)
        XCTAssertTrue(app.buttons["example.org"].waitForExistence(timeout: 30))
        app.buttons["Tabs"].tap()
        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))

        let list = app.staticTexts["Open here"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        list.press(forDuration: 0.05, thenDragTo: list.withOffset(CGVector(dx: 0, dy: 500)),
                   withVelocity: .fast, thenHoldForDuration: 0)
        list.press(forDuration: 0.1, thenDragTo: list.withOffset(CGVector(dx: 0, dy: 260)),
                   withVelocity: .slow, thenHoldForDuration: 0.5)
        XCTAssertFalse(done.waitForNonExistence(timeout: 2))

        // Beside the header's buttons, on its empty part.
        let header = done.coordinate(withNormalizedOffset: CGVector(dx: -3, dy: 0.5))
        header.press(forDuration: 0.1, thenDragTo: header.withOffset(CGVector(dx: 0, dy: 400)))
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))
    }
}
