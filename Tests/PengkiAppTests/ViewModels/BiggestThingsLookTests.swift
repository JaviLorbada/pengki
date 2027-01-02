import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("What else is big, on the biggest things screen")
struct BiggestThingsLookTests {
    private let listings = FakeListings(extras: Extras(simulators: sampleSimulators), android: AndroidReport())
    private let large = FakeLargeThings()
    private let trip = LargeThing(path: "/h/Movies/Trip.mov", kind: .video, kilobytes: 90_000_000)

    private func model() -> BiggestThingsViewModel {
        self.listings.agents = []
        return BiggestThingsViewModel(
            window: FakeNavigation(),
            scan: FakeScanResults([ItemResult(item: .npmCache, paths: ["/n"], kilobytes: 9, location: "")]),
            listings: self.listings,
            large: self.large,
            apps: FakeRunningApps(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            finder: RecordingFileRevealer(),
        )
    }

    @Test
    func `it looks once every screen's list is in, and leaves those folders out`() {
        let model = self.model()
        self.listings.isScanTaskRunning = true
        model.lookIfDue()
        self.listings.isScanTaskRunning = false
        self.listings.agents = nil
        model.lookIfDue()
        #expect(self.large.looks.isEmpty)

        self.listings.agents = []
        model.lookIfDue()
        model.lookIfDue()
        #expect(self.large.looks.count == 1)
        #expect(self.large.looks.first?.contains("/n") == true)
    }

    @Test
    func `what it found is in the one list`() {
        self.large.found = [FoundThing(thing: self.trip)]
        #expect(self.model().things.first?.name == "Trip.mov")
    }

    @Test
    func `it says it looks until it is done, and only then what it couldn't`() {
        self.large.missed = [MissedFolder(path: "/h/Desktop", reason: .wouldAsk)]
        let model = self.model()
        #expect(model.lookingText != nil, "it is about to")
        model.lookIfDue()
        #expect(model.lookingText != nil)
        #expect(model.lookSummary == nil)
        model.filter = .gatheringDust
        #expect(model.lookingText == nil)
        model.filter = .everything

        self.large.look = .ended
        #expect(model.lookingText == nil)
        #expect(model.lookSummary?.notes.count == 2, "nothing found, and where it didn't look")
        model.filter = .gatheringDust
        #expect(model.lookSummary == nil)
        model.filter = .everything
        self.listings.isScanTaskRunning = true
        #expect(model.lookSummary == nil)
    }

    @Test
    func `the inspector says what happens to one it found: it can go, why it stays, or that it is in the Trash`(
    ) async throws {
        self.large.look = .ended
        self.large.found = [FoundThing(thing: self.trip)]
        let model = self.model()
        let trip = try #require(model.things.first)
        let found = try #require(model.found(trip))
        #expect(model.whatHappens(to: trip).hasPrefix("Move to Trash asks first"))
        self.large.protection = .system
        await model.removal.inspect(found)
        #expect(model.whatHappens(to: trip).hasPrefix("Pengki can't move it to the Trash: it belongs to macOS"))

        self.large.found[0].isInTrash = true
        #expect(model.whatHappens(to: trip).contains("Put Back returns it"))
        let cache = try #require(model.things.last)
        #expect(model.found(cache) == nil)
        #expect(model.whatHappens(to: cache) == cache.whatHappens)
    }

    @Test
    func `a row's Put Back selects the row and brings the thing back`() async throws {
        self.large.look = .ended
        self.large.found = [FoundThing(thing: self.trip, isInTrash: true)]
        let model = self.model()
        try await model.putBack(#require(model.things.last))
        #expect(self.large.putBacks.isEmpty, "a cache has none")
        try await model.putBack(#require(model.things.first))
        #expect(self.large.putBacks == [self.trip.path])
        #expect(model.current?.place.path == self.trip.path)
    }

    @Test
    func `one in the Trash stays listed past the first 50, as its Put Back is only there`() {
        let films = (1...50).map { LargeThing(path: "/h/Movies/\($0).mov", kind: .video, kilobytes: 90_000_000) }
        let notes = LargeThing(path: "/h/Work/Notes", kind: .folder, kilobytes: 2)
        self.large.found = films.map { FoundThing(thing: $0) }
        let model = self.model()
        #expect(model.things.count == 50)

        self.large.found.append(FoundThing(thing: notes, isInTrash: true))
        #expect(model.things.count == 51)
        #expect(model.things.last?.place.path == notes.path)
        #expect(model.note.hasPrefix("the first 50 of "), "the caches are still left out")
    }
}
