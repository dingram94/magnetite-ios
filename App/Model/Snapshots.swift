import Observation
import UIKit
import WebKit

/// Pictures of the pages open here, for the tabs' cards in the sidebar. One
/// is taken of the page on screen: when it has loaded, when the sidebar
/// comes up over it, and when another tab takes its place. It is kept in
/// the caches until its tab closes, so a tab shows its page again after
/// the next start; a private tab's is held in memory only.
@MainActor @Observable
final class Snapshots {
    /// How high a picture is for its width: the top of the page.
    static let shape: CGFloat = 1.2

    /// Goes up when a picture was taken, so cards look again.
    private(set) var taken = 0
    @ObservationIgnored private var loaded: [Tab.ID: UIImage?] = [:]
    /// Of private tabs: never written anywhere.
    @ObservationIgnored private var unkept: [Tab.ID: UIImage] = [:]
    @ObservationIgnored private let dir = URL.cachesDirectory.appending(path: "snapshots")

    /// The picture of `tab`'s page, if one was taken.
    func image(for tab: Tab.ID) -> UIImage? {
        _ = taken
        if let image = unkept[tab] { return image }
        if let known = loaded[tab] { return known }
        let image = UIImage(contentsOfFile: file(tab).path(percentEncoded: false))
        loaded[tab] = .some(image)
        return image
    }

    /// Take a picture of `page` as it is on screen now. `kept`: also for
    /// the next start (not a private tab's, nor one of a space that keeps
    /// nothing).
    func take(of page: WebPage, for tab: Tab.ID, kept: Bool) {
        let view = page.view
        // Only what is on screen can be drawn, and a page that failed shows
        // the app's own words in its place.
        guard view.window != nil, view.bounds.width > 0, view.url != nil, page.failure == nil else { return }
        let config = WKSnapshotConfiguration()
        let width = view.bounds.width
        config.rect = CGRect(x: 0, y: 0, width: width, height: min(view.bounds.height, width * Self.shape))
        config.snapshotWidth = 200
        // As it stands: the page may leave the screen right after this.
        config.afterScreenUpdates = false
        view.takeSnapshot(with: config) { [weak self] image, _ in
            MainActor.assumeIsolated {
                guard let self, let image else { return }
                if kept {
                    self.loaded[tab] = .some(image)
                    let file = self.file(tab), dir = self.dir
                    Task.detached(priority: .utility) {
                        guard let data = image.jpegData(compressionQuality: 0.7) else { return }
                        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                        try? data.write(to: file, options: .atomic)
                    }
                } else {
                    self.unkept[tab] = image
                }
                self.taken += 1
            }
        }
    }

    /// `tab` closed: its picture goes.
    func forget(_ tab: Tab.ID) {
        unkept[tab] = nil
        loaded[tab] = nil
        try? FileManager.default.removeItem(at: file(tab))
    }

    /// At the start: the pictures of tabs that are no longer open go.
    func keepOnly(_ tabs: Set<Tab.ID>) {
        let names = Set(tabs.map { "\($0.uuidString).jpg" })
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        for file in files where !names.contains(file.lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// Memory runs short: the pictures read from the caches are read again
    /// when a card shows.
    func unload() {
        loaded = [:]
    }

    private func file(_ tab: Tab.ID) -> URL {
        dir.appending(path: "\(tab.uuidString).jpg")
    }
}
