import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat
import PengkiKit
import Testing
@testable import PengkiApp

/// What VoiceOver finds in the menu bar panel for the caches.
@MainActor
@Suite("Menu bar panel's rows")
struct PanelCacheRowTests {
    private let fake = FakeApp()

    private func panel() -> (AppCoordinator, AccessibilityTree) {
        let app = self.fake.app()
        app.showResults(sampleResults)
        return (app, AccessibilityTree(MenuBarPanelView().environment(models: app), width: 280, height: 440))
    }

    @Test
    func `each cache is a button with its name and size, and a press anywhere on its row opens it`() throws {
        let (app, tree) = self.panel()
        let labels = Family.allCases.map { family in
            "\(family.name), \(SizeText.of(kilobytes: app.scan.tally.kilobytes(of: family)))"
        }
        let rows = tree.all.filter { $0.role == "AXButton" && labels.contains($0.label) }
        #expect(rows.map(\.label) == labels)
        #expect(
            rows.allSatisfy { $0.frame.size == CGSize(width: 264, height: 24) },
            "past the panel's text, to 8 off its edges",
        )
        try #require(rows.last).press()
        #expect(app.window.screen == .cache(.otherTools))
        #expect(app.window.openRequests == 1)
    }
}
