import Observation
import PengkiKit

/// The biggest things' own state: which of them the list shows, the one
/// selected, and what the screen says about them. Only opening one leaves the
/// list, for its own screen, where it is cleaned; nothing is removed from here.
@MainActor
@Observable
final class BiggestThingsViewModel {
    /// The list's picker sets it.
    var filter: ThingsFilter = .gatheringDust
    /// Which one is selected.
    private(set) var selectedPlace: BigThing.Place?
    /// Selects the one opened on its own screen, once that shows.
    var onOpen: (@MainActor (BigThing.Place) -> Void)?

    /// The most rows the list shows: past these, none is big.
    private let limit = 50
    private let window: any Navigation
    private let scan: any ScanResults
    private let listings: any Listings
    private let apps: any RunningApps
    private let preferences: Preferences
    private let finder: any FileRevealing

    init(
        window: any Navigation,
        scan: any ScanResults,
        listings: any Listings,
        apps: any RunningApps,
        preferences: Preferences,
        finder: any FileRevealing,
    ) {
        self.window = window
        self.scan = scan
        self.listings = listings
        self.apps = apps
        self.preferences = preferences
        self.finder = finder
    }

    /// The things the list shows, what frees the most first.
    var things: [BigThing] {
        Array(self.found.prefix(self.limit))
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
            "From every screen. What frees the most comes first."
        }
    }

    /// Beside the list's title: when a thing is flagged, or how many are
    /// left out.
    var note: String {
        let count = self.found.count
        if count > self.limit {
            return "the first \(self.limit) of \(count)"
        }
        return self.filter == .gatheringDust ? "flagged after \(self.preferences.staleDays) days unused" : ""
    }

    /// What the list says while it is empty.
    var emptyText: String {
        if self.listings.isScanTaskRunning {
            return "Looking for the biggest things…"
        }
        return self.biggest.list(.everything).isEmpty ? "Nothing found yet." : "Nothing is flagged as unused."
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
            running: self.apps.running,
            now: self.scan.statusFacts.now,
            staleDays: self.preferences.staleDays,
        )
    }
}
