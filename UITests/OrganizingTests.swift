import XCTest

/// Sorting and tidying from the phone: a favorite, a pinned tile or a card
/// held and moved, its menu, the folders of the pinned tabs, and the
/// settings' pages for tabs, pinned tabs and website data. Needs the demo
/// sync server of magnetite-mobile-core and a fresh install of the app. It
/// changes the demo chain; start the server again before the other tests.
final class OrganizingTests: XCTestCase {
    private let server = XCUIApplication.demoServer
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad)
        app = XCUIApplication()
        app.launch()
        app.backToStart()
        app.joinDemoChain()
    }

    func testATileHeldAndMovedIsSortedAndAFolderTakesIt() {
        let waiting = app.images["Waiting to sync"]
        // A favorite, carried onto another, takes its place in the row.
        let (first, second) = (app.buttons["Wikipedia"].firstMatch, app.buttons["OpenStreetMap"].firstMatch)
        XCTAssertLessThan(first.frame.midX, second.frame.midX)
        carry(first, to: second)
        XCTAssertGreaterThan(first.frame.midX, second.frame.midX)
        XCTAssertTrue(waiting.waitForNonExistence(timeout: 10), "written into the chain")

        // A pinned page carried onto a folder goes into it: out of the
        // tiles at the top of the tree, and the folder counts it.
        let (page, folder) = (app.pinned("Magnetite"), app.pinned("Reading"))
        XCTAssertEqual(folder.value as? String, "2 pages")
        carry(page, to: folder)
        XCTAssertTrue(page.waitForNonExistence(timeout: 5))
        XCTAssertEqual(folder.value as? String, "3 pages")
        XCTAssertTrue(waiting.waitForNonExistence(timeout: 10), "written into the chain")

        // The folder's sheet has it. Held there, its menu moves it out again.
        folder.tap()
        let inside = app.inFolder("Magnetite")
        XCTAssertTrue(inside.waitForExistence(timeout: 5))
        inside.press(forDuration: 1.2)
        app.buttons["Move to Top Level"].tap()
        XCTAssertTrue(inside.waitForNonExistence(timeout: 5))

        // A folder inside, deleted from its own "…", leaves what it held
        // in the folder around it.
        app.inFolder("Later").tap()
        XCTAssertTrue(app.inFolder("MDN Web Docs").waitForExistence(timeout: 5))
        app.touchable("More").tap()
        app.buttons["Delete Folder"].tap()
        XCTAssertTrue(app.inFolder("Later").waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.inFolder("MDN Web Docs").waitForExistence(timeout: 5))
        XCTAssertTrue(app.inFolder("Rust").exists)
        app.closeSheet()
        XCTAssertTrue(page.waitForExistence(timeout: 5), "back at the top")
        XCTAssertTrue(waiting.waitForNonExistence(timeout: 10))

        // Let go at a folder's left edge, a tile goes before it, not into it.
        XCTAssertGreaterThan(page.frame.midX, folder.frame.midX)
        let edge = folder.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5))
        page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 1.0, thenDragTo: edge, withVelocity: .slow, thenHoldForDuration: 0.5)
        sleep(1)
        XCTAssertTrue(page.exists, "not inside the folder")
        XCTAssertLessThan(page.frame.midX, folder.frame.midX)
        XCTAssertEqual(folder.value as? String, "2 pages")
        XCTAssertTrue(waiting.waitForNonExistence(timeout: 10))
        // The phone wrote all of it itself.
        XCTAssertEqual(demo("apply"), "0", "nothing left for a desktop")
    }

    func testACardHeldShowsItsMenuAndMovedTakesAnothersPlace() {
        // More tabs than the space's page shows at once.
        for address in ["https://example.org/", "https://example.com/", "https://example.net/",
                        "https://www.iana.org/help/example-domains", "https://www.iana.org/"] {
            app.open(URL(string: address)!)
            XCTAssertTrue(app.buttons["address"].waitForExistence(timeout: 30))
            sleep(2)
        }
        XCTAssertTrue(app.buttons["iana.org"].waitForExistence(timeout: 30))
        // Over a page, the sidebar comes up at the open tabs, the newest first.
        app.buttons["Tabs"].tap()
        let (one, other) = (app.card("Internet Assigned"), app.card("Example Domains"))
        XCTAssertTrue(one.waitForExistence(timeout: 5))
        XCTAssertTrue(one.isHittable && other.isHittable)
        let up = app.buttons["list.up"]
        XCTAssertTrue(up.waitForExistence(timeout: 5), "at the open tabs")

        // Carried onto the card beside it, a card takes its place.
        let before = (one.frame.midX, other.frame.midX)
        carry(one, to: other)
        XCTAssertEqual(one.frame.midX, before.1, accuracy: 4)
        XCTAssertEqual(other.frame.midX, before.0, accuracy: 4)

        // Held and let go, it shows what can be done with it.
        one.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Duplicate Tab"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Pin in “Home”"].exists)
        app.touchable("Close Tab").tap()
        XCTAssertTrue(one.waitForNonExistence(timeout: 5))
        XCTAssertTrue(other.exists)

        // Up to what is pinned, and down again by a swipe that begins on a
        // card: it scrolls the list, as one that begins anywhere else.
        app.showPinned()
        XCTAssertTrue(app.pinned("Reading").waitForExistence(timeout: 5))
        XCTAssertTrue(app.pinned("Reading").isHittable)
        let start = other.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
        start.press(forDuration: 0.02, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -300)),
                    withVelocity: .fast, thenHoldForDuration: 0)
        sleep(1)
        XCTAssertFalse(app.pinned("Reading").exists && app.pinned("Reading").isHittable, "scrolled away")
    }

    func testTheSettingsSortPinnedTabsAndTidyTabsAndWebsiteData() {
        // A pinned page that went elsewhere offers the way back.
        app.pinned("Reading").tap()
        app.inFolder("Rust").tap()
        XCTAssertTrue(app.buttons["address"].waitForExistence(timeout: 15))
        app.buttons["address"].tap()
        app.textFields["Search or enter address"].typeText("\(server)/demo/ads\n")
        XCTAssertTrue(app.webViews.staticTexts["Content blocking"].waitForExistence(timeout: 30))
        app.buttons["More"].tap()
        app.buttons["Back to “Rust”"].tap()
        XCTAssertTrue(app.webViews.staticTexts["Content blocking"].waitForNonExistence(timeout: 30))
        app.buttons["Tabs"].tap()

        // The space's pinned tabs in the settings: a new folder.
        app.buttons["Settings"].firstMatch.tap()
        app.staticTexts["Name, icon and color of this space"].firstMatch.tap()
        app.staticTexts["Pinned Tabs"].firstMatch.tap()
        app.navigationBars.buttons["New Folder"].tap()
        let name = app.textFields["Name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.typeText("Tools")
        app.buttons["Add"].tap()
        XCTAssertTrue(app.staticTexts["Tools"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()

        // When tabs are archived, as the desktop offers it.
        app.staticTexts["Tabs"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Archive Tabs After"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()

        // The sites that keep something here.
        app.collectionViews.firstMatch.swipeUp()
        app.staticTexts["Data and Privacy"].firstMatch.tap()
        app.staticTexts["Website Data"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Website Data"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.searchFields["Search Sites"].exists)
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["settings.done"].tap()
        // The folder made in the settings is a tile of the space's page.
        app.showPinned()
        XCTAssertTrue(app.pinned("Tools").waitForExistence(timeout: 5))
    }

    /// Hold `item`, move it over `target`, let go.
    private func carry(_ item: XCUIElement, to target: XCUIElement) {
        let middle = CGVector(dx: 0.5, dy: 0.5)
        item.coordinate(withNormalizedOffset: middle)
            .press(forDuration: 1.0, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5)),
                   withVelocity: .slow, thenHoldForDuration: 0.5)
        sleep(1)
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
