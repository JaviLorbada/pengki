import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Biggest things screen")
struct BiggestThingsViewModelTests {
    private let window = FakeNavigation()
    private let listings = FakeListings(extras: Extras(simulators: sampleSimulators))
    private let preferences = Preferences(storage: InMemoryPreferencesStore())
    private let finder = RecordingFileRevealer()

    private func model(_ results: [ItemResult] = []) -> BiggestThingsViewModel {
        BiggestThingsViewModel(
            window: self.window,
            scan: FakeScanResults(results),
            listings: self.listings,
            large: FakeLargeThings(),
            apps: FakeRunningApps(),
            preferences: self.preferences,
            finder: self.finder,
        )
    }

    @Test
    func `it starts with everything, and the picker shows what is gathering dust, by the days Settings flags`() {
        let model = self.model()
        #expect(model.things.count == sampleSimulators.count)
        #expect(model.note.isEmpty)
        let everything = model.subtitle

        model.filter = .gatheringDust
        #expect(model.subtitle != everything)
        #expect(model.things.map(\.name) == ["iPhone 16 Pro", "iPhone Air", "iPhone 17 Pro", "iPhone 17"])
        #expect(model.note == "flagged after 30 days unused")
        self.preferences.staleDays = 90
        #expect(model.things.map(\.name) == ["iPhone Air", "iPhone 17"])
        #expect(model.note == "flagged after 90 days unused")
    }

    @Test
    func `the Overview's items are in the list too`() {
        let model = self.model([ItemResult(item: .npmCache, paths: ["/n"], kilobytes: 90_000_000, location: "")])
        model.filter = .everything
        #expect(model.things.first?.place == .item(.npmCache, nil))
    }

    @Test
    func `the first is shown until the arrows move from it, stopping at either end`() {
        let model = self.model()
        let places = model.things.map(\.place)
        #expect(model.current?.place == places[0])
        #expect(model.select(.up) == places[0])
        #expect(model.select(.down) == places[1])
        #expect(model.current?.place == places[1])

        self.listings.extras = nil
        #expect(model.current == nil)
        #expect(model.select(.down) == nil)
    }

    @Test
    func `selecting one stays in the list, and the arrows go on from it`() throws {
        self.window.show(.biggestThings)
        let model = self.model()
        model.onOpen = { _ in Issue.record("It opened") }
        let places = model.things.map(\.place)
        try model.select(#require(model.things.dropFirst(2).first))
        #expect(model.current?.place == places[2])
        #expect(model.select(.up) == places[1])
        #expect(self.window.screen == .biggestThings)
    }

    @Test
    func `the picker and new listings keep the one selected while it is listed`() throws {
        let model = self.model()
        model.filter = .everything
        let booted = try #require(model.things.last)
        model.select(booted)
        model.filter = .gatheringDust
        #expect(model.current == model.things.first, "it isn't flagged")
        model.filter = .everything
        #expect(model.current == booted)
        self.listings.extras = Extras(simulators: sampleSimulators.reversed())
        #expect(model.current == booted)
    }

    @Test(arguments: [ScanRow.State.waiting, .measuring, .measured])
    func `a cache stays selected all through a new scan`(_ state: ScanRow.State) throws {
        let scan = FakeScanResults()
        let model = BiggestThingsViewModel(
            window: self.window,
            scan: scan,
            listings: self.listings,
            large: FakeLargeThings(),
            apps: FakeRunningApps(),
            preferences: self.preferences,
            finder: self.finder,
        )
        model.filter = .everything
        let place = BigThing.Place.item(.npmCache, nil)
        scan.tally = Tally(ordered: [ScanRow(.npmCache, .measured, kilobytes: 9)])
        try model.select(#require(model.things.first { $0.place == place }))

        scan.tally = Tally(ordered: [ScanRow(.npmCache, state, kilobytes: 9, previous: 9)])
        #expect(model.current?.place == place)
    }

    @Test
    func `opening one shows its own screen before selecting it there, and it stays selected here`() throws {
        let model = self.model()
        var opened: [(place: BigThing.Place, on: Screen)] = []
        model.onOpen = { opened.append(($0, self.window.screen)) }
        let thing = try #require(model.things.last)
        model.open(thing)
        #expect(opened.map(\.place) == [thing.place])
        #expect(opened.map(\.on) == [.simulators])
        #expect(model.current == thing)
    }

    @Test
    func `one that no screen lists opens in Finder, and the list stays`() {
        self.window.show(.biggestThings)
        let model = self.model()
        model.onOpen = { _ in Issue.record("It has no screen to open on") }
        let trip = LargeThing(path: "/h/Movies/Trip.mov", kind: .video, kilobytes: 9000)
        model.open(BigThing(FoundThing(thing: trip), home: "/h", now: Date()))
        #expect(self.finder.revealed == [trip.path])
        #expect(self.window.screen == .biggestThings)
    }

    @Test
    func `only the first 50 are listed, and the note says of how many`() {
        self.listings.extras = Extras(simulators: (1...60).map {
            Simulator(named: "iPhone \($0)", kilobytes: Int64($0 * 1000), daysAgo: 40)
        })
        let model = self.model()
        #expect(model.things.count == 50)
        #expect(model.things.first?.name == "iPhone 60")
        #expect(model.note == "the first 50 of 60")
    }

    @Test
    func `an empty list says whether it is still looking, has nothing, or has nothing flagged`() {
        let model = self.model()
        self.preferences.staleDays = 365
        model.filter = .gatheringDust
        #expect(model.emptyText == "Nothing is flagged as unused.")
        self.listings.extras = nil
        #expect(model.emptyText == "Nothing found yet.")
        self.listings.isScanTaskRunning = true
        #expect(model.emptyText == "Looking for the biggest things…")
    }
}
