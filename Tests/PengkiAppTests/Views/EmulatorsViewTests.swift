import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The emulators on the SDK's screen, their inspector and their question, as
/// VoiceOver finds them.
@MainActor
@Suite("Emulators on the SDK's screen")
struct EmulatorsViewTests {
    private let fake = FakeApp()

    private func scannedApp() async -> AppCoordinator {
        self.fake.write(256, to: ".android/avd/Pixel.avd")
        self.fake.write(64, to: "Library/Android/sdk/platforms/android-36")
        let app = await self.fake.scannedApp()
        app.window.show(.androidSDK)
        return app
    }

    private func labels(_ view: some View, in app: AppCoordinator, width: CGFloat) -> [String] {
        AccessibilityTree(view.environment(models: app), width: width, height: 1200)
            .all
            .map { "\($0.label)\($0.value)" }
    }

    @Test(arguments: [420, 900])
    func `an emulator moves to the Trash, and the rest of the SDK only reveals`(width: CGFloat) async throws {
        let app = await self.scannedApp()
        let screen = self.labels(AndroidSDKContentView(), in: app, width: width)
        #expect(screen.count { $0 == "Move to Trash" } == 1 && screen.contains("Reveal in Finder"))

        try app.android.select(#require(app.scan.android?.emulators.first))
        let emulator = self.labels(AndroidInspectorView(), in: app, width: 320)
        #expect(emulator.contains("Move to Trash") && emulator.contains("Reveal in Finder"))
        try app.android.select(#require(app.scan.android?.platforms.first))
        #expect(!self.labels(AndroidInspectorView(), in: app, width: 320).contains("Move to Trash"))
    }

    @Test
    func `the question reads whole, and Put Back stands above the list after it`() async throws {
        let app = await self.scannedApp()
        let pixel = try #require(app.scan.android?.emulators.first)
        let question = TrashQuestion(entry: pixel, use: .emulator(EmulatorUse(isRunning: true)))
        let sheet = self.labels(MoveToTrashSheetView(question: question), in: app, width: 420)
        let size = SizeText.of(kilobytes: pixel.kilobytes)
        #expect(sheet.contains("Move the Pixel emulator to the Trash?"))
        #expect(sheet.contains("Pixel, \(size), Its apps and data can't be downloaded again"))
        #expect(sheet.contains(question.cautions[0]))

        #expect(!self.labels(AndroidSDKContentView(), in: app, width: 900).contains("Put Back"))
        await app.android.remove(TrashQuestion(entry: pixel, use: .emulator(EmulatorUse())))
        #expect(self.labels(AndroidSDKContentView(), in: app, width: 900).contains("Put Back"))
    }
}
