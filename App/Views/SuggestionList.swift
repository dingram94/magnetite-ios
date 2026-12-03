import SwiftUI

/// What the address field offers while typing (`Browser.suggestions`), on
/// glass. `chosen` runs once a row was picked.
struct SuggestionList: View {
    @Environment(Browser.self) private var browser
    let text: String
    /// The most it may take; it is shorter when it has fewer rows.
    let maxHeight: CGFloat
    /// A copied link is there to open (`linkCopied`).
    var copied = false
    let chosen: () -> Void

    /// A row's height, to size the list without measuring it.
    private static let rowHeight: CGFloat = 58

    var body: some View {
        let rows = browser.suggestions(for: text)
        // For a new tab, before anything is typed.
        let offer = copied && text.isEmpty
        Group {
            if !rows.isEmpty || offer {
                ScrollView {
                    VStack(spacing: 0) {
                        if offer {
                            Button(action: paste) {
                                HStack(spacing: 12) {
                                    symbol("doc.on.clipboard")
                                    lines(String(localized: "Copied Link"), String(localized: "Paste and Go"))
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 16)
                                .frame(height: Self.rowHeight)
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                        }
                        ForEach(rows) { row in
                            Button { pick(row) } label: { label(row) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollDismissesKeyboard(.never)
                .frame(height: min(CGFloat(rows.count + (offer ? 1 : 0)) * Self.rowHeight + 12, maxHeight))
                .glass(in: RoundedRectangle(cornerRadius: 26, style: .continuous), interactive: false)
            }
        }
    }


    /// Go to the link copied. Reading it, the system asks first when it is
    /// another app's. The link may stand alone or inside other text.
    private func paste() {
        let board = UIPasteboard.general
        let web = { (url: URL?) in url.flatMap { ["http", "https"].contains($0.scheme?.lowercased() ?? "") ? $0 : nil } }
        var link = web(board.url)
        if link == nil, let text = board.string {
            let links = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
            // The first web link: one may follow an email address.
            let found = links?.matches(in: text, range: NSRange(text.startIndex..., in: text)).lazy.compactMap { web($0.url) }.first
            link = Address.address(in: text) ?? found
        }
        // Nothing to go to after all (or the reader said no to pasting):
        // typing goes on.
        guard let link else { return }
        browser.load(link)
        chosen()
    }

    /// Whether a web link is there to paste, alone or inside copied text.
    /// The question does not read it. The bar asks as typing starts: the
    /// list itself is no view while it has no rows.
    static func linkCopied() async -> Bool {
        let found = try? await UIPasteboard.general.detectedPatterns(for: [\.probableWebURL])
        return found?.contains(\.probableWebURL) == true
    }

    private func pick(_ row: Suggestion) {
        switch row {
        case let .address(url), let .search(url): browser.load(url)
        case let .visit(visit): visit.page.map(browser.load)
        case let .tab(tab): browser.show(tab)
        case let .page(page, space):
            browser.show(space: space)
            browser.open(page)
        }
        chosen()
    }

    private func label(_ row: Suggestion) -> some View {
        HStack(spacing: 12) {
            switch row {
            case let .address(url):
                symbol("globe")
                lines(text, "Open \(Address.site(of: url))")
            case .search:
                symbol("magnifyingglass")
                lines("“\(text)”", "Search with \(Address.searchEngine)")
            case let .tab(tab):
                SiteMark(title: tab.title, url: tab.url.absoluteString, size: 30)
                lines(tab.label, "\(Address.site(of: tab.url)) · Open here")
            case let .page(page, space):
                SiteMark(title: page.title, url: page.url, size: 30)
                let site = URL(string: page.url).map(Address.site(of:)) ?? page.url
                lines(page.title.isEmpty ? site : page.title, "\(site) · \(space.title)")
            case let .visit(visit):
                SiteMark(title: visit.title, url: visit.url, size: 30)
                lines(visit.label, "\(visit.page.map(Address.site(of:)) ?? visit.url) · \(String(localized: "History"))")
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .frame(height: Self.rowHeight)
        .contentShape(.rect)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.body.weight(.medium))
            .foregroundStyle(.secondary)
            .frame(width: 30, height: 30)
    }

    private func lines(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .lineLimit(1)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}
