import Foundation
import Testing
@testable import PengkiApp
@testable import PengkiKit

@MainActor
@Suite("Moving Gradle's folders and emulators to the Trash")
struct AndroidViewModelTrashTests {
    private let window = FakeNavigation(.gradleCaches)
    private let listings = FakeListings(android: AndroidReport(
        emulators: [
            AndroidEntry(kind: .emulator, path: "/home/.android/avd/P.avd", title: "Pixel", kilobytes: 9_000_000),
        ],
        gradleCaches: [
            AndroidEntry(kind: .gradleCache, path: "/home/.gradle/caches", title: "Caches", kilobytes: 2_000_000),
            AndroidEntry(kind: .gradleCache, path: "/home/.gradle/init.d", title: "Scripts", kilobytes: 1_000_000),
        ],
    ))
    private let android: AndroidViewModel

    init() {
        self.android = AndroidViewModel(
            window: self.window,
            scan: self.listings,
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            finder: RecordingFileRevealer(),
        )
    }

    private var caches: AndroidEntry {
        self.listings.android?.gradleCaches[0] ?? sampleAndroid.gradleCaches[0]
    }

    private var scripts: AndroidEntry {
        self.listings.android?.gradleCaches[1] ?? sampleAndroid.gradleCaches[0]
    }

    /// Asks about `entry` and answers yes.
    private func remove(_ entry: AndroidEntry) async throws {
        await self.android.askToRemove(entry)
        try await self.android.remove(#require(self.android.removal.pending))
    }

    @Test
    func `it asks first, then says what went, and puts all of it back`() async throws {
        await self.android.askToRemove(self.caches)
        #expect(self.android.removal.pending?.entry == self.caches)
        #expect(self.listings.askedToRemove.isEmpty)
        #expect(self.android.trashedText == nil)

        try await self.android.remove(#require(self.android.removal.pending))
        #expect(self.android.removal.pending == nil)
        let size = SizeText.of(kilobytes: 2_000_000)
        #expect(self.android.trashedText == "Moved Gradle's caches folder to the Trash, \(size).")
        try await self.remove(self.scripts)
        let both = SizeText.of(kilobytes: 3_000_000)
        #expect(self.android.trashedText == "Moved 2 of Gradle's folders to the Trash, \(both).")

        await self.android.putBack()
        #expect(self.android.trashedText == nil)
        #expect(self.android.problem == nil)
    }

    @Test
    func `a build that starts after the question is said in another, and then it may go`() async throws {
        await self.android.askToRemove(self.caches)
        let first = try #require(self.android.removal.pending)
        self.listings.use = GradleUse(running: [.daemon])
        await self.android.remove(first)
        #expect(self.listings.askedToRemove.isEmpty)

        let second = try #require(self.android.removal.pending)
        #expect(second.isAgain && second.use == .gradle(self.listings.use))
        await self.android.remove(second)
        #expect(self.listings.askedToRemove == [self.caches.path])
        #expect(self.android.removal.pending == nil)
    }

    @Test(arguments: [
        (AndroidRemoval.gone, "Caches was already gone."),
        (.stayed(warning: "Skipped it: another disk is in it."), "Skipped it: another disk is in it."),
    ])
    func `one that didn't go says why, and there is nothing to put back`(
        removal: AndroidRemoval,
        problem: String,
    ) async throws {
        self.listings.removal = removal
        try await self.remove(self.caches)
        #expect(self.android.problem == problem)
        #expect(self.android.trashedText == nil)
        // Asking about another forgets it.
        await self.android.askToRemove(self.scripts)
        #expect(self.android.problem == nil)
    }

    @Test
    func `a folder that couldn't come back can be tried again, and one that left the Trash can't`() async throws {
        try await self.remove(self.caches)
        self.listings.isBusy = true
        await self.android.putBack()
        #expect(self.android.problem?.hasPrefix("Nothing was put back") == true)
        #expect(self.android.trashed.count == 1)

        self.listings.isBusy = false
        self.listings.putBackOutcome = PutBackOutcome(failed: [self.caches.path], replaced: [self.caches.path])
        await self.android.putBack()
        #expect(self.android.problem?.contains("Something new is in the same place") == true)
        #expect(self.android.trashed.count == 1)

        self.listings.putBackOutcome = PutBackOutcome(failed: [self.caches.path], missing: [self.caches.path])
        await self.android.putBack()
        #expect(self.android.problem?.contains("No longer in the Trash") == true)
        #expect(self.android.trashed.isEmpty)
    }

    @Test
    func `it asks nothing during a scan, about the SDK, or once another folder is selected`() async {
        self.listings.isScanTaskRunning = true
        await self.android.askToRemove(self.caches)
        #expect(self.android.removalBlock != nil)
        self.listings.isScanTaskRunning = false
        await self.android.askToRemove(sampleAndroid.platforms[0])
        let scripts = self.scripts
        self.listings.onUse = { [android] in android.select(scripts) }
        await self.android.askToRemove(self.caches)
        #expect(self.android.removal.pending == nil)
    }

    @Test
    func `a file of one that stayed is said apart, and can be put back`() async throws {
        self.window.screen = .androidSDK
        let pixel = try #require(self.listings.android?.emulators.first)
        let ini = CleanOutcome.Removed(original: "/home/.android/avd/P.ini", trashed: "/Trash/P.ini")
        self.listings.removal = .stayed(warning: "Some of it is in use.", left: [ini])
        try await self.remove(pixel)
        #expect(self.android.problem == "Some of it is in use.")
        #expect(self.android.trashedText == "Part of the Pixel emulator is in the Trash.")

        self.listings.removal = nil
        let tablet = AndroidEntry(kind: .emulator, path: "/home/.android/avd/T.avd", title: "Tablet", kilobytes: 1000)
        self.listings.android?.add(tablet)
        try await self.remove(tablet)
        let size = SizeText.of(kilobytes: 1000)
        #expect(self.android.trashedText
            == "Moved the Tablet emulator to the Trash, \(size). Part of the Pixel emulator is there too.")
        await self.android.putBack()
        #expect(self.android.trashed.isEmpty && self.android.trashedText == nil)
    }

    @Test
    func `an emulator goes and comes back on its own screen, apart from Gradle's folders`() async throws {
        try await self.remove(self.caches)
        self.window.screen = .androidSDK
        #expect(self.android.trashedText == nil)

        self.listings.emulatorUse = EmulatorUse(isRunning: true)
        let pixel = try #require(self.listings.android?.emulators.first)
        await self.android.askToRemove(pixel)
        #expect(self.android.removal.pending?.use == .emulator(EmulatorUse(isRunning: true)))
        try await self.android.remove(#require(self.android.removal.pending))
        #expect(self.listings.askedToRemove == [self.caches.path, pixel.path])
        let size = SizeText.of(kilobytes: 9_000_000)
        #expect(self.android.trashedText == "Moved the Pixel emulator to the Trash, \(size).")

        await self.android.putBack()
        #expect(self.android.trashed.isEmpty)
        self.window.screen = .gradleCaches
        #expect(self.android.trashed.map(\.entry) == [self.caches])
    }
}
