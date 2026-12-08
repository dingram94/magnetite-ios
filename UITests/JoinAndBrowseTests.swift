import XCTest

/// Joins the demo chain and opens a page from it. Needs the demo sync
/// server of magnetite-mobile-core on this machine
/// (`cargo run --example demo_server`) and a fresh install of the app.
final class JoinAndBrowseTests: XCTestCase {
    private let server = XCUIApplication.demoServer

    override func setUp() {
        continueAfterFailure = false
    }

    func testJoinShowsTheChainsSpacesAndOpensAPage() throws {
        // The steps are those of the narrow layout: the sidebar is a sheet.
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad)
        let app = XCUIApplication()
        app.launch()

        // The chain's first space, with its favorites and what is pinned
        // at the top of its tree: a page, and a folder.
        app.joinDemoChain()
        XCTAssertTrue(app.pinned("Magnetite").exists)
        XCTAssertFalse(app.pinned("Rust").exists, "inside a folder")
        keep("1-home-space")

        // A folder shows what it holds in a sheet, and a folder inside it
        // in the same sheet, with the way back.
        app.pinned("Reading").tap()
        XCTAssertTrue(app.inFolder("Rust").waitForExistence(timeout: 5))
        app.inFolder("Later").tap()
        XCTAssertTrue(app.inFolder("MDN Web Docs").waitForExistence(timeout: 5))
        XCTAssertFalse(app.inFolder("Rust").exists)
        app.buttons["Reading"].firstMatch.tap()
        XCTAssertTrue(app.inFolder("Rust").waitForExistence(timeout: 5))
        app.closeSheet()
        XCTAssertTrue(app.inFolder("Rust").waitForNonExistence(timeout: 5))

        app.space("Work").tap()
        XCTAssertTrue(app.pinned("magnetite").waitForExistence(timeout: 5))
        XCTAssertFalse(app.pinned("Magnetite").isHittable)
        keep("2-work-space")

        app.space("Home").tap()
        app.buttons["Example"].firstMatch.tap()
        XCTAssertTrue(app.webViews.staticTexts["Learn more"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["example.org"].exists)
        keep("3-page")

        // The tab is a card among those open here, in the space it was
        // opened from: the sidebar comes up at the cards.
        app.buttons["Tabs"].tap()
        XCTAssertTrue(app.staticTexts["Open here"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.card("Example Domain").waitForExistence(timeout: 5))
        XCTAssertTrue(app.card("Example Domain").isHittable)
        keep("4-sidebar-over-page")

        // The chain learns of the tab, a desktop takes it over, and at the
        // next sync it is closed here: the app is back on its start page,
        // Settings and the sidebar over the page are gone.
        openSettings(app)
        app.buttons["Sync Now"].tap()
        sleep(2)
        // "Done" is on the settings' first page: back to it.
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["settings.done"].tap()
        take()
        openSettings(app)
        app.buttons["Sync Now"].tap()
        XCTAssertTrue(app.staticTexts["No tabs open in this space. Type an address below, or pick a page above."]
            .waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Sync Now"].exists)
        keep("5-taken-over")

        // A site whose page was loaded here shows its icon from then on.
        app.buttons["Wikipedia"].firstMatch.tap()
        XCTAssertTrue(app.buttons["en.wikipedia.org"].waitForExistence(timeout: 30))
        sleep(6)
        app.buttons["Tabs"].tap()
        XCTAssertTrue(app.staticTexts["Open here"].waitForExistence(timeout: 5))
        keep("6-site-icon")
    }

    /// On an iPad the sidebar stays beside the page.
    func testOnAnIPadTheSidebarStaysBesideThePage() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        let app = XCUIApplication()
        app.launch()

        app.joinDemoChain()
        keep("ipad-1-no-tab")

        app.buttons["Example"].firstMatch.tap()
        XCTAssertTrue(app.webViews.staticTexts["Learn more"].waitForExistence(timeout: 30))
        // The page is open and the sidebar still there, with its card.
        XCTAssertTrue(app.buttons["Wikipedia"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["Open here"].exists)
        XCTAssertTrue(app.card("Example Domain").waitForExistence(timeout: 10))
        keep("ipad-2-page")

        app.buttons["Sidebar"].tap()
        XCTAssertTrue(app.buttons["Wikipedia"].firstMatch.waitForNonExistence(timeout: 5))
        keep("ipad-3-sidebar-hidden")
    }

    private func openSettings(_ app: XCUIApplication) {
        app.buttons["Settings"].firstMatch.tap()
        // "Sync" is further down the list than the screen shows.
        let sync = app.staticTexts["Sync"].firstMatch
        if !sync.waitForExistence(timeout: 2) { app.collectionViews.firstMatch.swipeUp() }
        sync.tap()
        XCTAssertTrue(app.buttons["Sync Now"].waitForExistence(timeout: 5))
    }

    /// The demo server plays a desktop that takes over every listed tab.
    private func take() {
        var request = URLRequest(url: URL(string: "\(server)/demo/take")!)
        request.httpMethod = "POST"
        let done = expectation(description: "taken")
        var count = ""
        URLSession.shared.dataTask(with: request) { data, _, _ in
            count = String(decoding: data ?? Data(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            done.fulfill()
        }.resume()
        wait(for: [done], timeout: 10)
        // More than one when the server still holds an earlier run's phone.
        XCTAssertGreaterThanOrEqual(Int(count) ?? 0, 1, "the phone listed its tab")
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
