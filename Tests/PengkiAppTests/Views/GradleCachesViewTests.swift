import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// Gradle's screen, its inspector and its question, as VoiceOver finds them.
@MainActor
@Suite("Gradle caches screen")
struct GradleCachesViewTests {
    private let fake = FakeApp()

    private func scannedApp() async -> AppCoordinator {
        self.fake.write(64, to: ".gradle/caches/modules-2")
        let app = await self.fake.scannedApp()
        app.window.show(.gradleCaches)
        return app
    }

    private func labels(_ view: some View, in app: AppCoordinator, width: CGFloat = 900) -> [String] {
        AccessibilityTree(view.environment(models: app), width: width, height: 900).all.map { "\($0.label)\($0.value)" }
    }

    @Test(arguments: [420, 900])
    func `a row and the inspector move it to the Trash, and the SDK's rows still only reveal`(width: CGFloat) async {
        let app = await self.scannedApp()
        #expect(self.labels(GradleCachesContentView(), in: app, width: width).contains("Move to Trash"))
        let inspector = self.labels(AndroidInspectorView(), in: app, width: 320)
        #expect(inspector.contains("Move to Trash") && inspector.contains("Reveal in Finder"))

        app.scan.showListings(extras: nil, android: sampleAndroid)
        app.window.show(.androidSDK)
        let sdk = self.labels(AndroidSDKContentView(), in: app, width: width)
        #expect(sdk.contains("Reveal in Finder") && !sdk.contains("Move to Trash"))
        #expect(!self.labels(AndroidInspectorView(), in: app, width: 320).contains("Move to Trash"))
    }

    @Test
    func `the question reads whole, and Put Back stands above the list after it`() async throws {
        let app = await self.scannedApp()
        let entry = try #require(app.android.current)
        let question = TrashQuestion(entry: entry, use: .gradle(GradleUse(running: [.daemon])))
        let sheet = self.labels(MoveToTrashSheetView(question: question), in: app, width: 420)
        let size = SizeText.of(kilobytes: entry.kilobytes)
        for text in [
            question.title,
            question.destination,
            "Dependency and build caches, \(size), Downloads again when needed",
            "Gradle is running. A build in progress may fail.",
            "Cancel",
            "Move to Trash",
        ] {
            #expect(sheet.contains(text), "\(text)")
        }

        #expect(!self.labels(GradleCachesContentView(), in: app).contains("Put Back"))
        await app.android.remove(TrashQuestion(entry: entry, use: .gradle(GradleUse())))
        let screen = self.labels(GradleCachesContentView(), in: app)
        #expect(screen.contains("Put Back"))
        #expect(try screen.contains(#require(app.android.trashedText)))
    }
}
