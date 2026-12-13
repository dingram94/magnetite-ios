import XCTest

/// The bar of a phone: the swipe along it, the sheet of the tab behind
/// "…", the sheet of the site at the start of the address, and what the
/// address and Back offer when held. Needs no sync chain, only the web.
final class BarTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad)
        app = XCUIApplication()
        app.launch()
    }

    /// Nothing copied is left behind: a simulator shares what is copied
    /// with the Mac it runs on, and so with every other simulator.
    override func tearDown() {
        UIPasteboard.general.items = []
    }

    /// A swipe along the bar shows the tab beside the one in front, and past
    /// the newest one a new tab, typing its address.
    func testASwipeAlongTheBarGoesThroughTheTabs() {
        open("https://example.org/", shows: "example.org")
        open("https://www.iana.org/", shows: "iana.org")

        // To the right: the tab opened before.
        swipeBar(by: 170)
        XCTAssertTrue(app.buttons["example.org"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["iana.org"].exists)
        // And back to the newer one.
        swipeBar(by: -170)
        XCTAssertTrue(app.buttons["iana.org"].waitForExistence(timeout: 5))
        // A short swipe changes nothing.
        swipeBar(by: -20)
        XCTAssertTrue(app.buttons["iana.org"].waitForExistence(timeout: 5))

        // Past the newest: the start page, with the keyboard for an address.
        let before = Int(app.buttons["Tabs"].value as? String ?? "") ?? 0
        swipeBar(by: -170)
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 5))
        app.typeText("example.org\n")
        XCTAssertTrue(app.buttons["example.org"].waitForExistence(timeout: 30))
        XCTAssertEqual(app.buttons["Tabs"].value as? String, "\(before + 1)")
    }

    /// The tab's sheet opens a new tab and closes the one in front.
    func testTheTabsSheetOpensAndClosesTabs() {
        open("https://example.org/", shows: "example.org")
        let before = Int(app.buttons["Tabs"].value as? String ?? "") ?? 0

        app.buttons["More"].tap()
        // What is done most, as tiles.
        XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Copy Link"].exists)
        XCTAssertTrue(app.buttons["New Private Tab"].firstMatch.exists)
        app.touchable("New Tab").tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 5))
        app.typeText("iana.org\n")
        XCTAssertTrue(app.buttons["iana.org"].waitForExistence(timeout: 30))
        XCTAssertEqual(app.buttons["Tabs"].value as? String, "\(before + 1)")

        app.buttons["More"].tap()
        app.touchable("Close Tab").tap()
        // No tab in front: the start page, with the card of the one left open.
        XCTAssertTrue(app.staticTexts["Open here"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Tabs"].exists)
        XCTAssertTrue(app.card("Example Domain").waitForExistence(timeout: 5))
    }

    /// "+" in the sidebar over a page starts a new tab, typing its address:
    /// the keyboard comes while the sidebar's sheet goes, and the bar rises
    /// onto it (once the two kept the app busy without end).
    func testTheSidebarsPlusOverAPageStartsANewTab() {
        open("https://example.org/", shows: "example.org")
        for _ in 0..<2 {
            app.buttons["Tabs"].tap()
            XCTAssertTrue(app.card("Example Domain").waitForExistence(timeout: 5))
            app.touchable("New Tab").tap()
            XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 8))
            cancel()
            // Back to the tab that is open, by its card on the start page.
            app.card("Example Domain").tap()
            XCTAssertTrue(app.buttons["Tabs"].waitForExistence(timeout: 8))
        }
    }

    /// The address, held, offers to copy it; a tap starts typing.
    func testTheAddressHeldOffersToCopyIt() {
        open("https://example.org/", shows: "example.org")

        app.buttons["address"].press(forDuration: 1)
        let copy = app.collectionViews.buttons["Copy Link"]
        XCTAssertTrue(copy.waitForExistence(timeout: 5))
        copy.tap()
        XCTAssertTrue(copy.waitForNonExistence(timeout: 5))
        // A tap still starts typing, the address in the field.
        app.buttons["address"].tap()
        XCTAssertEqual(app.textFields["Search or enter address"].value as? String, "https://example.org/")
        cancel()
    }

    /// Back, held, lists the pages the tab came from, to go to one of them.
    func testBackHeldListsThePagesBefore() {
        open("https://www.iana.org/", shows: "iana.org")
        // The bar's own button, not one a page may have.
        let back = app.buttons.matching(identifier: "Back").allElementsBoundByIndex.first { $0.isHittable }!
        XCTAssertFalse(back.isEnabled)
        app.webViews.links.firstMatch.tap()
        XCTAssertTrue(back.wait(for: \.isEnabled, toEqual: true, timeout: 30))

        back.press(forDuration: 1)
        // The one page before, by its place: whether a row's second line
        // (the site) reaches tests differs between iOS versions.
        let before = app.collectionViews.buttons.firstMatch
        XCTAssertTrue(before.waitForExistence(timeout: 5))
        XCTAssertEqual(app.collectionViews.buttons.count, 1)
        before.tap()
        XCTAssertTrue(back.wait(for: \.isEnabled, toEqual: false, timeout: 30))
        // Now there is a page to go forward to, and a button for it.
        XCTAssertTrue(app.buttons["Forward"].firstMatch.waitForExistence(timeout: 5))
    }

    /// The site's sheet, at the start of the address, changes the text size
    /// step by step and stays up meanwhile; asking for the desktop's pages
    /// loads the page again and sends the sheet away.
    func testTheSitesSheetChangesTheTextSizeAndAsksForTheDesktopSite() {
        open("https://example.org/", shows: "example.org")

        app.buttons["Site Settings"].tap()
        XCTAssertTrue(app.buttons["Find on Page"].waitForExistence(timeout: 5))
        let size = app.buttons["Actual Size"]
        XCTAssertEqual(size.value as? String, "100 %")
        let larger = app.buttons["Larger"]
        larger.tap()
        larger.tap()
        XCTAssertEqual(size.value as? String, "120 %")
        app.buttons["Smaller"].tap()
        XCTAssertEqual(size.value as? String, "110 %")
        // Back to the site's own size; the sheet stays.
        size.tap()
        XCTAssertEqual(size.value as? String, "100 %")
        XCTAssertTrue(larger.exists)

        app.buttons["Request Desktop Site"].tap()
        XCTAssertTrue(larger.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["example.org"].waitForExistence(timeout: 30))
        app.buttons["Site Settings"].tap()
        XCTAssertTrue(app.buttons["Request Mobile Site"].waitForExistence(timeout: 5))
        app.buttons["Request Mobile Site"].tap()
    }

    /// A new tab offers a copied web link, also one inside other text, and
    /// nothing for text without one.
    func testACopiedLinkIsOfferedForANewTab() {
        open("https://example.org/", shows: "example.org")
        let offer = app.staticTexts["Copied Link"]

        UIPasteboard.general.string = "nothing to open here"
        app.buttons["More"].tap()
        app.touchable("New Tab").tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 5))
        XCTAssertFalse(offer.waitForExistence(timeout: 2))
        cancel()

        UIPasteboard.general.string = "read https://www.iana.org/ first"
        app.textFields["Search or enter address"].tap()
        XCTAssertTrue(offer.waitForExistence(timeout: 5))
        // Typing takes the offer away: the rows are for what is typed.
        app.typeText("e")
        XCTAssertTrue(offer.waitForNonExistence(timeout: 5))
    }

    /// A tab is opened once more beside itself and moved to another space,
    /// from the tab's sheet; its card, held, offers both.
    func testATabIsDuplicatedAndMovedToAnotherSpace() {
        open("https://example.org/", shows: "example.org")
        let before = Int(app.buttons["Tabs"].value as? String ?? "") ?? 0

        app.buttons["More"].tap()
        app.buttons["Duplicate Tab"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == 'Tabs' AND value == %@", "\(before + 1)"))
            .firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["example.org"].waitForExistence(timeout: 30))

        // To the private space, which has no other tab: the tab stays on
        // screen, and the space in front is its new one.
        app.buttons["More"].tap()
        app.buttons["Move to Another Space"].tap()
        app.buttons["Private"].firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == 'Tabs' AND value == '1'"))
            .firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Private, example.org"].waitForExistence(timeout: 30))

        // Its card in the sheet, held.
        app.buttons["Tabs"].tap()
        let card = app.card("Example Domain")
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.press(forDuration: 1.2)
        // The sidebar's own menu, beside the card: a line per space to move to.
        XCTAssertTrue(app.buttons["Move to “Home”"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Duplicate Tab"].exists)
        XCTAssertTrue(app.buttons["Copy Link"].exists)
        app.touchable("Close Tab").tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'No tabs open'")).firstMatch
            .waitForExistence(timeout: 5))
    }

    /// Hand `address` to the app as another app would, and wait for its
    /// page: the bar then shows `site`.
    private func open(_ address: String, shows site: String) {
        app.open(URL(string: address)!)
        XCTAssertTrue(app.buttons[site].waitForExistence(timeout: 30))
    }

    /// End typing in the address field, with the bar's own button.
    private func cancel() {
        app.buttons.matching(identifier: "Cancel").allElementsBoundByIndex.first { $0.isHittable }?.tap()
    }

    /// Drag the address `by` points to the right (to the left: negative).
    private func swipeBar(by distance: CGFloat) {
        let start = app.buttons["address"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: distance, dy: 0)))
    }
}
