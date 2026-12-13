import XCTest

/// Changing the chain's sidebar and archive from the phone: the change shows
/// at once, marked as waiting, and the mark goes once the phone wrote it.
/// The demo server of magnetite-mobile-core plays a desktop (`/demo/apply`
/// makes what is left for one); run it on another port with
/// `TEST_RUNNER_DEMO_SERVER=http://localhost:…`.
final class EditingTests: XCTestCase {
    private let server = XCUIApplication.demoServer
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad)
        app = XCUIApplication()
        app.launch()
        app.joinDemoChain()
    }

    func testAPinAndARenameAreWrittenIntoTheChain() {
        // Pin the page of a favorite from the tab's sheet.
        app.buttons["Example"].firstMatch.tap()
        XCTAssertTrue(app.webViews.staticTexts["Learn more"].waitForExistence(timeout: 30))
        app.buttons["More"].tap()
        app.buttons["Pin"].tap()
        app.buttons["Tabs"].tap()
        // The pinned page shows at once; the mark that it waits goes as
        // soon as the phone wrote it into the chain. The tab is its card
        // now: the tile is marked as open.
        let waiting = app.images["Waiting to sync"]
        XCTAssertTrue(waiting.waitForNonExistence(timeout: 10))
        app.showPinned()
        XCTAssertTrue(app.pinned("Example Domain").waitForExistence(timeout: 5))
        // The sheet says so, and offers to take it back.
        app.buttons["Done"].firstMatch.tap()
        app.buttons["More"].tap()
        XCTAssertTrue(app.buttons["Unpin"].waitForExistence(timeout: 5))
        app.closeSheet()
        app.buttons["Tabs"].tap()
        app.showPinned()

        // Rename a favorite by holding it: its name heads the menu.
        app.buttons["Wikipedia"].firstMatch.press(forDuration: 1.2)
        app.buttons["Rename…"].tap()
        let name = app.alerts.textFields.firstMatch
        name.tap()
        name.clearAndType("Wiki")
        // The keyboard moves the alert: wait for it, or the tap misses.
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 5)
        app.alerts.buttons["Rename"].tap()
        XCTAssertTrue(app.buttons["Wiki"].waitForExistence(timeout: 5))
        XCTAssertTrue(waiting.waitForNonExistence(timeout: 10))

        // The phone wrote both itself: no desktop is asked to make them,
        // and they are still there after a sync.
        syncNow()
        XCTAssertEqual(demo("apply").trimmingCharacters(in: .whitespacesAndNewlines), "0", "nothing left for a desktop")
        syncNow()
        XCTAssertFalse(waiting.exists)
        XCTAssertTrue(app.buttons["Wiki"].exists)
        XCTAssertTrue(app.pinned("Example Domain").exists)

        // A favorite removed here goes to the chain's archive, and a tap
        // there brings it back as a tab and takes it out of the archive.
        app.buttons["Wiki"].firstMatch.press(forDuration: 1.2)
        app.buttons["Remove from Favorites"].tap()
        XCTAssertTrue(app.buttons["Wiki"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(waiting.waitForNonExistence(timeout: 10))
        openArchive()
        let archived = app.staticTexts["Wiki"]
        XCTAssertTrue(archived.waitForExistence(timeout: 5))
        archived.tap()
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 30))
        app.buttons["Tabs"].tap()
        XCTAssertTrue(waiting.waitForNonExistence(timeout: 10))
        openArchive()
        XCTAssertTrue(app.staticTexts["No Archived Tabs"].waitForExistence(timeout: 5), "still in the archive")

        // A tab closed here goes to the archive too, for the other devices
        // to bring back.
        app.navigationBars["Archive"].buttons["Done"].tap()
        app.open(URL(string: "\(server)/demo/ads")!)
        XCTAssertTrue(app.webViews.staticTexts["Content blocking"].waitForExistence(timeout: 30))
        // The tab's sheet keeps the page in the chain in three ways and
        // sends it to a desktop: a favorite, a bookmark (once per space),
        // and a tab that waits for a computer.
        app.buttons["More"].tap()
        app.buttons["Favorite"].tap()
        app.buttons["More"].tap()
        app.buttons["Bookmark"].tap()
        app.buttons["More"].tap()
        XCTAssertTrue(app.buttons["Bookmarked"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Bookmarked"].isEnabled)
        app.closeSheet()
        app.buttons["Tabs"].tap()
        XCTAssertTrue(app.buttons["Content blocking"].firstMatch.waitForExistence(timeout: 5), "a favorite")
        XCTAssertTrue(waiting.waitForNonExistence(timeout: 10))
        // Its card, closed by its button: a tab closed here goes to the
        // archive, for the other devices to bring back.
        let card = app.card("Content blocking")
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        app.close(card)
        XCTAssertTrue(card.waitForNonExistence(timeout: 5))
        openArchive()
        XCTAssertTrue(app.staticTexts["Content blocking"].waitForExistence(timeout: 5))
        app.navigationBars["Archive"].buttons["Done"].tap()

        // Sent to a desktop, a tab waits for one, on the space's page.
        app.open(URL(string: "https://example.org/")!)
        XCTAssertTrue(app.buttons["example.org"].waitForExistence(timeout: 30))
        app.buttons["More"].tap()
        app.buttons["Send to Desktop"].tap()
        XCTAssertTrue(app.staticTexts["Sent to your desktop"].waitForExistence(timeout: 5))
    }

    private func openArchive() {
        app.buttons["Library"].firstMatch.tap()
        app.buttons["Archive"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Archive"].waitForExistence(timeout: 5))
    }

    private func syncNow() {
        app.buttons["Settings"].firstMatch.tap()
        // "Sync" is further down the list than the screen shows.
        let sync = app.staticTexts["Sync"].firstMatch
        if !sync.waitForExistence(timeout: 2) { app.collectionViews.firstMatch.swipeUp() }
        sync.tap()
        let now = app.buttons["Sync Now"]
        XCTAssertTrue(now.waitForExistence(timeout: 5))
        now.tap()
        sleep(2)
        // "Done" is on the settings' first page: back to it.
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["settings.done"].tap()
    }

    /// Ask the demo server to play a desktop: `apply` makes the phones' changes.
    private func demo(_ action: String) -> String {
        var request = URLRequest(url: URL(string: "\(server)/demo/\(action)")!)
        request.httpMethod = "POST"
        let done = expectation(description: action)
        var answer = ""
        URLSession.shared.dataTask(with: request) { data, _, _ in
            answer = String(decoding: data ?? Data(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            done.fulfill()
        }.resume()
        wait(for: [done], timeout: 10)
        return answer
    }
}

extension XCUIElement {
    func clearAndType(_ text: String) {
        let current = value as? String ?? ""
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + text)
    }
}
