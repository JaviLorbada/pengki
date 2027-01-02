import Observation
import PengkiKit

/// The biggest things' own state: which of them the list shows, the one
/// selected, what the screen says about them, and when to look for what else is
/// big. Opening one leaves the list, for its own screen, where it is cleaned, or
/// for Finder. One without a screen goes to the Trash from here (`removal`).
@MainActor
@Observable
final class BiggestThingsViewModel {
    /// The list's picker sets it.
    var filter: ThingsFilter = .everything
    /// Which one is selected.
    private(set) var selectedPlace: BigThing.Place?
    /// Selects the one opened on its own screen, once that shows.
    var onOpen: (@MainActor (BigThing.Place) -> Void)?

    /// Moving one that no other screen lists to the Trash, and back.
    let removal: BigThingRemoval

    /// The most rows the list shows: past these, none is big.
    private let limit = 50
    private let window: any Navigation
    private let scan: any ScanResults
    private let listings: any Listings
    private let large: any LargeThingsFinding
    private let apps: any RunningApps
    private let preferences: Preferences
    private let finder: any FileRevealing

    init(
        window: any Navigation,
        scan: any ScanResults,
        listings: any Listings,
        large: any LargeThingsFinding & LargeThingMoving,
        apps: any RunningApps,
        preferences: Preferences,
        finder: any FileRevealing,
    ) {
        self.window = window
        self.scan = scan
        self.listings = listings
        self.large = large
        self.apps = apps
        self.preferences = preferences
        self.finder = finder
        self.removal = BigThingRemoval(large: large, listings: listings)
    }

    /// The things the list shows, what frees the most first.
    var things: [BigThing] {
        self.shown(of: self.found)
    }

    /// The selected thing while the list shows it, or else its first.
    var current: BigThing? {
        let things = self.things
        return things.first { $0.place == self.selectedPlace } ?? things.first
    }

    /// Selects `thing`, as a click does, for the inspector to show.
    func select(_ thing: BigThing) {
        self.selectedPlace = thing.place
    }

    /// Selects the thing above or below the one shown, as an arrow key does,
    /// and gives its place, for the list to scroll to.
    func select(_ move: RowMove) -> BigThing.Place? {
        guard let thing = move.row(in: self.things, from: self.current?.id) else {
            return nil
        }

        self.select(thing)
        return thing.place
    }

    /// Shows `thing` selected on its own screen, or in Finder when it has none.
    /// It stays selected here too, for coming back to the list.
    func open(_ thing: BigThing) {
        self.select(thing)
        if let screen = thing.place.screen {
            self.window.show(screen)
            self.onOpen?(thing.place)
        } else if let path = thing.place.path {
            self.finder.reveal(path)
        }
    }

    /// What the screen says under its title.
    var subtitle: String {
        switch self.filter {
        case .gatheringDust:
            "Flagged as unused on any screen. What frees the most comes first."
        case .everything:
            "From every screen, and what else is big. What frees the most comes first."
        }
    }

    /// Beside the list's title: when a thing is flagged, or how many are
    /// left out.
    var note: String {
        let found = self.found
        if self.shown(of: found).count < found.count {
            return "the first \(self.limit) of \(found.count)"
        }
        return self.filter == .gatheringDust ? "flagged after \(self.preferences.staleDays) days unused" : ""
    }

    /// What the list says while it is empty.
    var emptyText: String {
        if self.isLooking {
            return "Looking for the biggest things…"
        }
        return self.biggest.list(.everything).isEmpty ? "Nothing found yet." : "Nothing is flagged as unused."
    }

    /// The first of `found`, and any past them in the Trash: only this list
    /// has their Put Back.
    private func shown(of found: [BigThing]) -> [BigThing] {
        found.prefix(self.limit) + found.dropFirst(self.limit).filter(\.isInTrash)
    }

    private var found: [BigThing] {
        self.biggest.list(self.filter)
    }

    private var biggest: BiggestThings {
        BiggestThings(
            rows: self.scan.tally.rows,
            extras: self.listings.extras,
            android: self.listings.android,
            agents: self.listings.agents,
            found: self.large.found,
            home: self.home,
            running: self.apps.running,
            now: self.scan.statusFacts.now,
            staleDays: self.preferences.staleDays,
        )
    }

    private var home: String {
        self.listings.policy?.homeReal ?? ""
    }
}

// MARK: Removing one

extension BiggestThingsViewModel {
    /// What a look found at `thing`; nil for one that a screen lists.
    func found(_ thing: BigThing) -> FoundThing? {
        thing.place.path.flatMap { path in self.large.found.first { $0.id == path } }
    }

    /// What the inspector says about removing `thing`.
    func whatHappens(to thing: BigThing) -> String {
        guard let found = self.found(thing) else {
            return thing.whatHappens
        }
        guard !found.isInTrash else {
            return "It takes up space until you empty the Trash. Until then, Put Back returns it to where it was."
        }

        if case let .stays(reason) = self.removal.verdict(on: found) {
            return reason
        }
        return "Move to Trash asks first, and says what goes. You can put it back until you empty the Trash. "
            + "No clean ever takes it."
    }

    /// A row's Put Back.
    func putBack(_ thing: BigThing) async {
        if let found = self.found(thing) {
            self.select(thing)
            await self.removal.putBack(found)
        }
    }
}

// MARK: What else is big

extension BiggestThingsViewModel {
    /// Whether to look for what no other screen lists: none looked since the
    /// last scan, and every screen's list is in, so nothing is listed twice.
    var isLookDue: Bool {
        self.large.look == .due && !self.listings.isScanTaskRunning && self.listings.extras != nil
            && self.listings.android != nil && self.listings.agents != nil
    }

    /// Starts a look when one is due, for the screen to ask as it shows.
    func lookIfDue() {
        guard self.isLookDue else {
            return
        }

        self.large.look(besides: ListedFolders(
            rows: self.scan.tally.rows,
            extras: self.listings.extras,
            android: self.listings.android,
            agents: self.listings.agents,
            home: self.home,
        ).paths)
    }

    /// What the screen says over the list while there is more to come. It says
    /// nothing of the look beside what is flagged, as nothing a look finds is.
    var lookingText: String? {
        self.isLooking && self.filter == .everything && !self.things.isEmpty
            ? "Looking for what else is big on your Mac…"
            : nil
    }

    /// What it says of the look once that ended.
    var lookSummary: LargeThingsSummary? {
        guard self.large.look == .ended, !self.isLooking, self.filter == .everything else {
            return nil
        }

        return LargeThingsSummary(foundNothing: self.large.found.isEmpty, missed: self.large.missed, home: self.home)
    }

    private var isLooking: Bool {
        self.listings.isScanTaskRunning || self.large.look == .looking || self.isLookDue
    }
}
