import Foundation
import PengkiKit

/// When an item, or one of its parts, was last used, in words. While Xcode
/// is open, what it works in as it runs is "in use now". Otherwise the
/// newest change in its folders says when: where the tool writes as it
/// works, as a build writes its output, a change is a use, "used 3 weeks
/// ago"; where it writes only as it installs or downloads, a change is all
/// the date says, "changed 3 weeks ago". Once it is unused after Settings'
/// "Flag as unused after", it counts the days, "144 days unused", as the
/// other screens' flags do. A folder that changed too recently to count says
/// when, "changed 20 minutes ago", whoever wrote it, and one with an Xcode
/// archive says just that, "has an archive". A DerivedData project
/// whose project is gone says so, and one from a scan saved before dates says
/// how long ago it was built.
struct LastUse {
    private let item: Item
    private let date: Date?
    /// The day a DerivedData project was built, "2026-10-19", which says when
    /// without a date; nil for anything else.
    private let dayBuilt: String?
    /// Whether Xcode is open, for a row with something to clean or a part
    /// every project shares: which folders the open Xcode works in, it
    /// doesn't say.
    private let xcodeOpen: Bool
    /// Whether it is a DerivedData project whose project is gone, so that
    /// nothing builds into it again.
    private let gone: Bool
    /// Whether it changed so recently that it doesn't count yet.
    private let justChanged: Bool
    /// Whether it holds an Xcode archive, which says more than any date.
    private let holdsArchive: Bool
    private let now: Date
    /// Settings' "Flag as unused after", in days.
    private let unusedAfter: Int

    /// A row's, while it shows something to clean, this scan's or the last
    /// one's, or has only folders that don't count yet.
    init(row: ScanRow, running: Set<DeveloperApp>, now: Date, unusedAfter: Int) {
        let result = row.isLive || row.showsPrevious ? row.shownResult : nil
        let shows = !(result?.isEmpty ?? true)
        self.item = row.item
        self.date = shows ? result?.lastModified : row.onlyRecentChange
        self.justChanged = row.onlyRecentChange != nil
        self.holdsArchive = row.onlyHoldsArchive
        self.dayBuilt = nil
        self.xcodeOpen = shows && running.contains(.xcode)
        self.gone = false
        self.now = now
        self.unusedAfter = unusedAfter
    }

    /// A part's: a DerivedData project's, or one of the item's folders.
    init(part: ItemPart, of result: ItemResult, running: Set<DeveloperApp>, now: Date, unusedAfter: Int) {
        self.item = result.item
        self.holdsArchive = result.holdsArchive(part)
        switch part {
        case let .folder(path):
            let project = result.derivedData?.projects.first { $0.folder == path }
            let recentChange = result.uncountedFolder(path)?.lastChange
            self.date = recentChange ?? project?.lastModified ?? result.folderLastModified?[path]
            self.justChanged = recentChange != nil
            self.dayBuilt = if case let .built(day) = project?.status {
                day
            } else {
                nil
            }
            // A shared cache outside DerivedData is every project's; a
            // folder in DerivedData can be of one Xcode doesn't have open.
            self.xcodeOpen = running.contains(.xcode) && result.item != .derivedData
            self.gone = project?.status == .gone
        case .compilationCache,
             .moduleCache,
             .other:
            self.date = nil
            self.justChanged = false
            self.dayBuilt = nil
            self.xcodeOpen = running.contains(.xcode)
            self.gone = false
        }
        self.now = now
        self.unusedAfter = unusedAfter
    }

    /// "in use now", "used 3 weeks ago", "changed yesterday", "144 days
    /// unused", "project gone", "built 3 weeks ago"; nil when nothing says.
    var text: String? {
        if self.holdsArchive {
            return "has an archive"
        }
        if self.gone {
            return "project gone"
        }
        if self.xcodeOpen, self.xcodeWorksIn {
            return "in use now"
        }
        guard let date else {
            return self.dayBuilt.map { "built \(TimeAgo(now: self.now).text(day: $0))" }
        }

        let days = self.days(since: date)
        return self.justChanged || days < self.unusedAfter
            ? "\(self.isUse && !self.justChanged ? "used" : "changed") "
                + StatusText.relative(min(date, self.now), to: self.now)
            : DaysUnused(days, isUse: self.isUse).text
    }

    /// How recently, for how its words show; nil when there is no date to go by.
    var recency: Recency? {
        if self.gone {
            return .unused
        }
        if self.xcodeOpen, self.xcodeWorksIn {
            return .inUse
        }
        if self.justChanged {
            return .justChanged
        }
        if self.holdsArchive {
            return .holdsArchive
        }
        return self.date.map { self.days(since: $0) < self.unusedAfter ? .recent : .unused }
    }

    /// When it was last used or changed, to sort by: now while it is in
    /// use, and never later than now; nil when there is no date to go by.
    var lastTouched: Date? {
        if self.xcodeOpen, self.xcodeWorksIn {
            return self.now
        }
        return self.date.map { min($0, self.now) }
    }

    /// Whole days, as the kit counts a simulator's.
    private func days(since date: Date) -> Int {
        Int((self.now.timeIntervalSince(date) / (24 * 3600)).rounded(.down))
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
