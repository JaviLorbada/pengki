import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// An emulator to the Trash and back, on a fake home.
@MainActor
@Suite("An emulator to the Trash and back")
struct EmulatorFlowTests {
    private let fake = FakeApp()

    private var avd: String {
        "\(self.fake.home.path)/.android/avd"
    }

    private var names: [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: self.avd)) ?? []).sorted()
    }

    /// The app on the SDK's screen, with one emulator, moved to the Trash.
    private func appWithoutPixel() async throws -> (app: AppCoordinator, pixel: AndroidEntry) {
        self.fake.write(256, to: ".android/avd/Pixel.avd")
        try Data("path=\(self.avd)/Pixel.avd\n".utf8).write(to: URL(fileURLWithPath: "\(self.avd)/Pixel.ini"))
        let app = await self.fake.scannedApp()
        app.window.show(.androidSDK)
        let pixel = try #require(app.scan.android?.emulators.first)
        await app.android.askToRemove(pixel)
        try await app.android.remove(#require(app.android.removal.pending))
        return (app, pixel)
    }

    @Test
    func `it leaves the list with its file, and both come back`() async throws {
        let (app, pixel) = try await self.appWithoutPixel()
        #expect(self.names.isEmpty && app.scan.android?.emulators == [])
        await app.android.putBack()
        #expect(self.names == ["Pixel.avd", "Pixel.ini"] && app.scan.android?.emulators == [pixel])
        #expect(app.android.problem == nil && app.android.trashed.isEmpty)
    }

    @Test
    func `only its file back doesn't list it again`() async throws {
        let (app, pixel) = try await self.appWithoutPixel()
        let parts = try #require(app.android.trashed.first).removed.filter { $0.original.hasSuffix(".ini") }
        var trashed = [TrashedEntry(entry: pixel, removed: parts)]
        #expect(await app.scan.putBack(&trashed)?.failed == [])
        #expect(self.names == ["Pixel.ini"] && app.scan.android?.emulators == [])
    }

    @Test
    func `one that can't come back whole can be tried again`() async throws {
        let (app, pixel) = try await self.appWithoutPixel()
        self.fake.write(64, to: ".android/avd/Pixel.avd")
        await app.android.putBack()
        #expect(app.android.problem?.contains("Something new is in the same place") == true)
        #expect(self.names == ["Pixel.avd"] && app.android.trashed.map(\.entry) == [pixel])

        try FileManager.default.removeItem(atPath: "\(self.avd)/Pixel.avd")
        await app.android.putBack()
        #expect(self.names == ["Pixel.avd", "Pixel.ini"] && app.android.trashed.isEmpty)
    }
}
