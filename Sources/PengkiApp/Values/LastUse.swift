import Foundation
import PengkiKit

/// When an item, or one of its parts, was last used, in words. While Xcode
/// is open, what it works in as it runs is "in use now". Otherwise the
/// newest change in its folders says when: where the tool writes as it
/// works, as a build writes its output, a change is a use, "used 3 weeks
/// ago"; where it writes only as it installs or downloads, a change is all
/// the date says, "changed 3 weeks ago".
struct LastUse {
    private let item: Item
    private let date: Date?
    /// Whether Xcode is open, for a row with something to clean or a part
    /// every project shares: which folders the open Xcode works in, it
    /// doesn't say.
    private let xcodeOpen: Bool
    private let now: Date

    /// A row's, while it shows something to clean, this scan's or the last one's.
    init(row: ScanRow, running: Set<DeveloperApp>, now: Date) {
        let result = row.isLive || row.showsPrevious ? row.shownResult : nil
        let shows = !(result?.isEmpty ?? true)
        self.item = row.item
        self.date = shows ? result?.lastModified : nil
        self.xcodeOpen = shows && running.contains(.xcode)
        self.now = now
    }

    /// A part's: a DerivedData project's, or one of the item's folders.
    init(part: ItemPart, of result: ItemResult, running: Set<DeveloperApp>, now: Date) {
        self.item = result.item
        switch part {
        case let .folder(path):
            self.date = result.derivedData?.projects.first { $0.folder == path }?.lastModified
                ?? result.folderLastModified?[path]
            self.xcodeOpen = false
        case .compilationCache,
             .moduleCache,
             .other:
            self.date = nil
            self.xcodeOpen = running.contains(.xcode)
        }
        self.now = now
    }

    /// "in use now", "used 3 weeks ago", "changed yesterday"; nil when
    /// there is no date to go by.
    var text: String? {
        if self.xcodeOpen, self.xcodeWorksIn {
            return "in use now"
        }
        guard let date else {
            return nil
        }

        return "\(self.isUse ? "used" : "changed") \(StatusText.relative(min(date, self.now), to: self.now))"
    }

    /// The words on a line of their own: "Used 3 weeks ago".
    var capitalized: String? {
        self.text.map { $0.prefix(1).uppercased() + $0.dropFirst() }
    }

    /// Whether Xcode works in the item as it runs: it indexes and builds
    /// into DerivedData and the compilation cache, and resolves packages
    /// into the shared checkouts.
    private var xcodeWorksIn: Bool {
        [.derivedData, .compilationCache, .sourcePackages].contains(self.item)
    }

    /// Whether the item's tool writes to it as it works, so that its newest
    /// change is its last use.
    private var isUse: Bool {
        switch self.item {
        // Xcode indexes and builds into DerivedData, builds write their
        // caches and folders, and installing on a device writes its deltas.
        case .derivedData,
             .compilationCache,
             .deviceInstalls,
             .swiftpmBuilds,
             .xcodeBuilds,
             .gradleBuilds,
             .cargoBuilds:
            true
        // Written as a device first connects, a package downloads or
        // resolves, or an install runs, then only read; and a simulator
        // without a runtime can't run at all.
        case .simulators,
             .deviceSupport,
             .swiftpmCache,
             .sourcePackages,
             .cocoapodsPods,
             .nodeModules,
             .npmCache,
             .homebrew,
             .toolCaches:
            false
        }
    }
}
