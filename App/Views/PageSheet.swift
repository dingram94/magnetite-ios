import SwiftUI

/// What can be done with the tab in front, in a sheet from the bar's "…":
/// the page's name, what is done most as tiles (share it, keep it in the
/// chain), then the tab, new tabs, and closing. What belongs to the site
/// (how its pages are shown) is in `SiteSheet`, at the address.
struct PageSheet: View {
    @Environment(Browser.self) private var browser
    @Environment(\.dismiss) private var dismiss
    let page: WebPage
    /// Send the sheet away and do this once it is gone: what takes the
    /// tab from the screen (closing it, a new tab) takes the bar's button
    /// along that holds the sheet, and a sheet left without it stays up.
    let after: (@escaping () -> Void) -> Void

    /// The page's address, if it is a web page.
    private var web: URL? {
        page.url.flatMap { ["http", "https"].contains($0.scheme?.lowercased() ?? "") ? $0 : nil }
    }

    var body: some View {
        let tab = browser.frontTab
        let space = tab.flatMap { tab in browser.spaces.first { $0.id == tab.space } }
        // The chain's sidebar can take the page: not a private tab's.
        let chained = tab.map { browser.sync.joined && !browser.isPrivate($0) } ?? false
        ScrollView {
            VStack(spacing: 12) {
                header(space)
                tiles(space: chained && browser.sync.sidebar != nil ? space : nil)
                if let tab {
                    SheetGroup {
                        // A pinned page or favorite that went elsewhere: its own page again.
                        if let home = browser.origin(of: tab, showing: page.url), let url = URL(string: home.url) {
                            SheetRow("Back to “\(home.title.isEmpty ? Address.site(of: url) : home.title)”",
                                     "arrow.uturn.backward") {
                                browser.load(url)
                                dismiss()
                            }
                        }
                        if chained {
                            SheetRow("Send to Desktop", "laptopcomputer.and.arrow.down") {
                                after { browser.sendToDesktop(tab) }
                            }
                        }
                        if browser.spaces.count > 1 {
                            Menu {
                                ForEach(browser.spaces.filter { $0.id != tab.space }, id: \.id) { other in
                                    Button {
                                        browser.move(tab, to: other)
                                        dismiss()
                                    } label: {
                                        // Its icon as the sidebar draws it, where it is a symbol.
                                        if let symbol = SpaceIcon.symbol(for: other.icon) {
                                            Label(other.title, systemImage: symbol)
                                        } else {
                                            Text(other.title)
                                        }
                                    }
                                }
                            } label: {
                                SheetRow.label("Move to Another Space", "arrow.right.square", more: true)
                            }
                            .menuIcons()
                        }
                        SheetRow("Duplicate Tab", "plus.square.on.square") {
                            browser.duplicate(tab)
                            dismiss()
                        }
                    }
                }
                SheetGroup {
                    SheetRow("New Tab", "plus") {
                        after { browser.newTab() }
                    }
                    SheetRow("New Private Tab", "theatermasks") {
                        after { browser.newTab(in: Browser.privateSpace) }
                    }
                }
                if let tab {
                    SheetGroup {
                        SheetRow("Close Tab", "xmark", destructive: true) {
                            after { browser.close(tab) }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 26)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .tint(browser.space.tint)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color(.systemGroupedBackground))
    }

    private func header(_ space: Space?) -> some View {
        HStack(spacing: 12) {
            SiteMark(title: page.title, url: page.url?.absoluteString ?? "", size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(page.title.isEmpty ? (page.url.map(Address.site(of:)) ?? "") : page.title)
                    .font(.headline)
                    .lineLimit(1)
                Text([page.url.map(Address.site(of:)), space?.title].compactMap { $0 }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
    }

    /// What is done most, side by side. With a chain: keeping the page in
    /// `space` as a pinned page, a favorite or a bookmark; a page that is
    /// one already can stop being one here.
    @ViewBuilder private func tiles(space: Space?) -> some View {
        if let url = page.url {
            HStack(spacing: 8) {
                ShareLink(item: Links.shared(url)) { SheetTile.label("Share", "square.and.arrow.up") }
                    .buttonStyle(.plain)
                if let space, let web {
                    let address = web.absoluteString
                    if let pin = space.pinned.lazy.compactMap(\.item.page).first(where: { $0.url == address }) {
                        SheetTile("Unpin", "pin.slash.fill", on: true) {
                            browser.change { await $0.remove(pin.id) }
                            dismiss()
                        }
                    } else {
                        SheetTile("Pin", "pin") {
                            browser.change { await $0.pin(web, title: page.title, in: space) }
                            dismiss()
                        }
                    }
                    if let favorite = space.favorites.first(where: { $0.url == address }) {
                        SheetTile("Favorite", "star.fill", on: true) {
                            browser.change { await $0.remove(favorite.id) }
                            dismiss()
                        }
                    } else {
                        SheetTile("Favorite", "star") {
                            browser.change { await $0.addFavorite(web, title: page.title, in: space) }
                            dismiss()
                        }
                    }
                    // A bookmark is saved once per space; taken out again in
                    // the library or in Settings.
                    if space.bookmarks.contains(where: { $0.item.page?.url == address }) {
                        SheetTile("Bookmarked", "bookmark.fill", on: true) {}
                            .disabled(true)
                    } else {
                        SheetTile("Bookmark", "bookmark") {
                            browser.change { await $0.addBookmark(web, title: page.title, in: space) }
                            dismiss()
                        }
                    }
                } else {
                    SheetTile("Copy Link", "link") {
                        Links.copy(url)
                        dismiss()
                    }
                }
            }
            if space != nil {
                SheetGroup {
                    SheetRow("Copy Link", "link") {
                        Links.copy(url)
                        dismiss()
                    }
                }
            }
        }
    }

}

/// What belongs to the site in front, in a sheet from the start of its
/// address: how its pages are shown (text size, the desktop's pages, with
/// or without ads) and finding in the page. The size and the switches work
/// without the sheet closing.
struct SiteSheet: View {
    @Environment(Browser.self) private var browser
    @Environment(\.dismiss) private var dismiss
    let page: WebPage

    /// The page's address, if it is a web page.
    private var web: URL? {
        page.url.flatMap { ["http", "https"].contains($0.scheme?.lowercased() ?? "") ? $0 : nil }
    }

    /// Whether the site's ads are blocked; `nil`: blocking is off, or the
    /// page is no web page.
    private var blocked: Bool? {
        guard browser.blocker.enabled, let web else { return nil }
        return !browser.blocker.isAllowed(web)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                SiteMark(title: page.title, url: page.url?.absoluteString ?? "", size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(page.url.map(Address.site(of:)) ?? "")
                        .font(.headline)
                        .lineLimit(1)
                    Text("For every page of this site")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 4)
            .accessibilityElement(children: .combine)
            SheetGroup {
                textSize
                if let blocked, let web {
                    // For the whole site, in every tab; the page loads again.
                    HStack(spacing: 0) {
                        SheetRow.title("Block Ads", "shield")
                        Spacer(minLength: 8)
                        Toggle("Block Ads", isOn: Binding(get: { blocked }, set: { on in
                            browser.blocker.allow(Address.site(of: web), !on)
                            page.reload()
                        }))
                        .labelsHidden()
                        // The system's switch is made for a taller row than
                        // a sheet's: a little smaller, it sits in this one.
                        .scaleEffect(0.82, anchor: .trailing)
                    }
                    .padding(.trailing, 14)
                    .frame(height: SheetRow.height)
                }
            }
            SheetGroup {
                // A request: the site decides what it sends, and many send
                // the same page either way.
                SheetRow(page.desktopSite ? "Request Mobile Site" : "Request Desktop Site",
                         page.desktopSite ? "iphone" : "desktopcomputer") {
                    page.desktopSite.toggle()
                    dismiss()
                }
            }
            SheetGroup {
                SheetRow("Find on Page", "doc.text.magnifyingglass") {
                    dismiss()
                    // Its bar takes the keyboard once the sheet is gone.
                    Task {
                        try? await Task.sleep(for: .milliseconds(450))
                        page.findOnPage()
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 26)
        .tint(browser.space.tint)
        .presentationDetents([.height(blocked == nil ? 300 : 360), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color(.systemGroupedBackground))
    }

    /// The page's text size, step by step: the sheet stays. One control:
    /// smaller, the size (a tap: the site's own), larger.
    private var textSize: some View {
        HStack(spacing: 10) {
            SheetRow.title("Text Size", "textformat.size")
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                Button { page.zoom(by: -1) } label: {
                    Image(systemName: "minus").frame(width: 40, height: 32).contentShape(.rect)
                }
                .disabled(page.zoom <= 0.5)
                .accessibilityLabel("Smaller")
                Divider().frame(height: 16)
                Button { page.zoomReset() } label: {
                    Text(verbatim: "\(Int((page.zoom * 100).rounded())) %")
                        .monospacedDigit()
                        .frame(width: 62, height: 32)
                        .contentShape(.rect)
                }
                .accessibilityLabel("Actual Size")
                .accessibilityValue("\(Int((page.zoom * 100).rounded())) %")
                Divider().frame(height: 16)
                Button { page.zoom(by: 1) } label: {
                    Image(systemName: "plus").frame(width: 40, height: 32).contentShape(.rect)
                }
                .disabled(page.zoom >= 3)
                .accessibilityLabel("Larger")
            }
            .font(.subheadline.weight(.medium))
            .buttonStyle(.plain)
            .background(Color(.tertiarySystemFill), in: .capsule)
        }
        .padding(.trailing, 12)
        .frame(height: SheetRow.height)
    }
}

/// The spaces by name, from a tap on the space's title in the sidebar:
/// each with its icon and what is open and pinned in it; the private one
/// apart. A tap shows the space.
struct SpacesSheet: View {
    @Environment(Browser.self) private var browser
    @Environment(Sync.self) private var sync
    @Environment(\.dismiss) private var dismiss
    /// Asked for a new space: the sheet goes first.
    let add: () -> Void

    var body: some View {
        let own = browser.spaces.filter { $0.id != Browser.privateSpace.id }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Spaces")
                    .font(.title3.weight(.bold))
                    .padding(.horizontal, 4)
                    .accessibilityAddTraits(.isHeader)
                SheetGroup {
                    ForEach(own, id: \.id) { row($0) }
                }
                SheetGroup {
                    row(Browser.privateSpace)
                }
                if sync.joined, sync.sidebar != nil {
                    SheetGroup {
                        SheetRow("New Space", "plus") {
                            dismiss()
                            add()
                        }
                        .foregroundStyle(.tint)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 26)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .tint(browser.space.tint)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color(.systemGroupedBackground))
    }

    private func row(_ space: Space) -> some View {
        let front = space.id == browser.space.id
        return Button {
            browser.show(space: space)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                SpaceIcon(space: space, size: 20)
                    .frame(width: 38, height: 38)
                    .background((space.tint ?? .accentColor).opacity(0.16), in: .rect(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 2) {
                    Text(space.title)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                    Text(holds(space))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if front {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(space.tint ?? .accentColor)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(front ? .isSelected : [])
    }

    /// What `space` holds here: the tabs open in it, and its pinned pages.
    private func holds(_ space: Space) -> String {
        let open = browser.tabs(in: space).count
        let pinned = space.pinned.compactMap(\.item.page).count
        var parts: [String] = []
        parts.append(open == 0 ? String(localized: "No open tabs") : String(localized: "\(open) open"))
        if pinned > 0 { parts.append(String(localized: "\(pinned) pinned")) }
        return parts.joined(separator: " · ")
    }
}

/// Rows of a sheet that belong together, on one ground, a line between them.
struct SheetGroup<Rows: View>: View {
    @ViewBuilder let rows: Rows

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        // Each row with a line above it, but the first.
        _VariadicView.Tree(Lined()) { rows }
            .background(Color.tile, in: shape)
            .overlay(shape.strokeBorder(.quaternary))
    }

    private struct Lined: _VariadicView_MultiViewRoot {
        func body(children: _VariadicView.Children) -> some View {
            VStack(spacing: 0) {
                ForEach(children) { child in
                    if child.id != children.first?.id { Divider().padding(.leading, 50) }
                    child
                }
            }
        }
    }
}

/// One row of a sheet: what it does, and its symbol before it.
struct SheetRow: View {
    static let height: CGFloat = 48
    let title: LocalizedStringKey
    let symbol: String
    var destructive = false
    let action: () -> Void

    init(_ title: LocalizedStringKey, _ symbol: String, destructive: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.destructive = destructive
        self.action = action
    }

    var body: some View {
        Button(action: action) { Self.label(title, symbol) }
            .buttonStyle(.plain)
            .foregroundStyle(destructive ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
    }

    /// A row's symbol and words, as wide as the row; `more`: it leads on.
    static func label(_ title: LocalizedStringKey, _ symbol: String, more: Bool = false) -> some View {
        HStack(spacing: 0) {
            Self.title(title, symbol)
            Spacer(minLength: 8)
            if more {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .padding(.trailing, 14)
            }
        }
        .frame(height: height)
        .contentShape(.rect)
    }

    /// A row's symbol and words.
    static func title(_ title: LocalizedStringKey, _ symbol: String) -> some View {
        HStack(spacing: 0) {
            Image(systemName: symbol)
                .frame(width: 50)
            Text(title)
                .lineLimit(1)
        }
    }
}

/// One of a sheet's tiles: a symbol over a word. `on`: the page is that
/// already, and the tile takes it back.
struct SheetTile: View {
    let title: LocalizedStringKey
    let symbol: String
    var on = false
    let action: () -> Void

    init(_ title: LocalizedStringKey, _ symbol: String, on: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.on = on
        self.action = action
    }

    var body: some View {
        Button(action: action) { Self.label(title, symbol, on: on) }
            .buttonStyle(.plain)
            .accessibilityAddTraits(on ? .isSelected : [])
    }

    static func label(_ title: LocalizedStringKey, _ symbol: String, on: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(height: 24)
            Text(title)
                .font(.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 64)
        .background(on ? AnyShapeStyle(.tint.opacity(0.14)) : AnyShapeStyle(Color.tile), in: shape)
        .overlay(shape.strokeBorder(.quaternary))
        .contentShape(shape)
    }
}
