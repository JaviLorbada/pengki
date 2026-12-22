import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Android screens")
struct AndroidViewModelTests {
    private let window = FakeNavigation()
    private let listings = FakeListings(android: sampleAndroid)
    private let finder = RecordingFileRevealer()

    private var android: AndroidViewModel {
        AndroidViewModel(
            window: self.window,
            scan: self.listings,
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            finder: self.finder,
        )
    }

    @Test
    func `Reveal in Finder opens Finder on the entry's folder`() {
        let entry = sampleAndroid.gradleCaches[0]
        self.android.reveal(entry)
        #expect(self.finder.revealed == [entry.path])
    }

    @Test
    func `the SDK screen lists emulators, then system images, platforms, build tools and the rest`() {
        let model = self.android
        self.window.show(.androidSDK)
        let android = sampleAndroid
        #expect(model.entries == android.emulators + android.systemImages + android.platforms
            + android.buildTools + android.otherSDKParts)
        self.window.show(.androidStudios)
        #expect(model.entries == android.studios)
        self.window.show(.gradleCaches)
        #expect(model.entries == android.gradleCaches)
    }

    @Test
    func `the inspector shows the selected entry, else the first flagged, else the first`() {
        var android = sampleAndroid
        // An emulator used today comes first; the system image unused since 2025 is flagged.
        android.emulators[0].lastUsed = Date()
        self.listings.android = android
        let model = self.android
        self.window.show(.androidSDK)
        #expect(model.current == android.systemImages[0])
        model.select(android.platforms[0])
        #expect(model.current == android.platforms[0])
        self.window.show(.androidStudios)
        #expect(model.current == android.studios[0])
    }

    @Test
    func `the arrows move through the screen's cards in the order they list, stopping at either end`() {
        let model = self.android
        self.window.show(.androidSDK)
        let entries = model.entries
        for _ in entries {
            _ = model.select(.up)
        }
        #expect(model.current == entries.first)
        for entry in entries.dropFirst() {
            #expect(model.select(.down) == entry.path)
        }
        #expect(model.select(.down) == entries.last?.path)
        // Another screen's selection stays where it was.
        self.window.show(.gradleCaches)
        #expect(model.select(.down) == sampleAndroid.gradleCaches[0].path)
        self.window.show(.androidSDK)
        #expect(model.current == entries.last)
        self.listings.android = nil
        #expect(model.select(.down) == nil)
    }

    @Test
    func `each Android screen keeps its own selection`() {
        let model = self.android
        self.window.show(.androidSDK)
        model.select(sampleAndroid.platforms[0])
        self.window.show(.gradleCaches)
        #expect(model.current == sampleAndroid.gradleCaches[0])
        self.window.show(.androidSDK)
        #expect(model.current == sampleAndroid.platforms[0])
    }
}
