import XCTest

/// What several tests ask of the app: joining the demo chain, the row of
/// spaces, and the sheets over the space's page.
extension XCUIApplication {
    /// The demo chain's sync code (32 zero bytes).
    static let demoWords = Array(repeating: "abandon", count: 23).joined(separator: " ") + " art"
    /// The demo sync server of magnetite-mobile-core; another port with
    /// `TEST_RUNNER_DEMO_SERVER=http://localhost:…`.
    static let demoServer = ProcessInfo.processInfo.environment["DEMO_SERVER"] ?? "http://localhost:8787"

    /// A tab an earlier test left in front is closed: the space's page is
    /// the start page again.
    func backToStart() {
        while buttons["More"].waitForExistence(timeout: 2) {
            buttons["More"].tap()
            touchable("Close Tab").tap()
            sleep(1)
        }
    }

    /// Close every tab open in the space in front, from its page.
    func closeAllTabs() {
        if buttons["Close All"].firstMatch.exists { buttons["Close All"].firstMatch.tap() }
        while card("").exists { close(card("")) }
    }

    /// Join the demo chain, unless the app is in it (joined by a test
    /// before this one, in the same run). Waits for the chain's favorites.
    func joinDemoChain(file: StaticString = #filePath, line: UInt = #line) {
        if buttons["Join a Sync Chain"].firstMatch.waitForExistence(timeout: 3) {
            buttons["Join a Sync Chain"].firstMatch.tap()
            buttons["Your own server"].tap()
            let address = textFields["https://sync.example.org"]
            address.tap()
            address.typeText(Self.demoServer)
            let code = textFields["24 words"]
            code.tap()
            code.typeText(Self.demoWords)
            let join = buttons["Join"]
            join.tap()
            // The keyboard may still take the first tap for itself.
            if !join.waitForNonExistence(timeout: 3) { join.tap() }
        }
        XCTAssertTrue(buttons["Wikipedia"].firstMatch.waitForExistence(timeout: 15), file: file, line: line)
    }

    /// The button of space `name`, in the row of spaces below the sidebar.
    func space(_ name: String) -> XCUIElement {
        buttons.matching(identifier: "space.switch").matching(NSPredicate(format: "label == %@", name)).firstMatch
    }

    /// The name of the space in front, at the head of its page: a tap lists
    /// the spaces.
    var spaceTitle: XCUIElement {
        buttons.matching(identifier: "space.title").allElementsBoundByIndex.first { $0.isHittable }
            ?? buttons.matching(identifier: "space.title").firstMatch
    }

    /// What is pinned in the space in front, by its name: a page or a folder.
    func pinned(_ name: String) -> XCUIElement {
        buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'pinned.' AND label == %@", name)).firstMatch
    }

    /// A page or a folder inside the folder whose sheet is up.
    func inFolder(_ name: String) -> XCUIElement {
        buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'folder.' AND label == %@", name)).firstMatch
    }

    /// The card of the tab open here whose page is named `title`.
    func card(_ title: String) -> XCUIElement {
        buttons.matching(NSPredicate(format: "identifier == 'tab.card' AND label BEGINSWITH %@", title)).firstMatch
    }

    /// Close the tab of `card` by the button in its corner.
    func close(_ card: XCUIElement) {
        let frame = card.frame
        buttons.matching(NSPredicate(format: "label == 'Close'")).allElementsBoundByIndex
            .first { $0.isHittable && frame.insetBy(dx: -4, dy: -4).contains($0.frame) }?.tap()
    }

    /// Over a page, the space's page opens at the open tabs: back up to
    /// what is pinned.
    func showPinned() {
        let up = buttons["list.up"]
        if up.waitForExistence(timeout: 2) {
            up.tap()
            _ = up.waitForNonExistence(timeout: 3)
        }
    }

    /// Send the sheet in front away, by a pull down.
    func closeSheet() {
        swipeDown(velocity: .fast)
        sleep(1)
    }

    /// The button of that name that can be touched: a hardware keyboard's
    /// key of the same name is in the hierarchy too, hidden. A sheet's row
    /// below what the sheet shows comes into view with a pull on the sheet.
    func touchable(_ name: String) -> XCUIElement {
        let all = buttons.matching(identifier: name)
        if let found = all.allElementsBoundByIndex.first(where: { $0.isHittable }) { return found }
        swipeUp()
        return all.allElementsBoundByIndex.first { $0.isHittable } ?? all.firstMatch
    }
}
