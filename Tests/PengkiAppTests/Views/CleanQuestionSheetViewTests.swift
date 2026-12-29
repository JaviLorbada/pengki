import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

@MainActor
@Suite("Clean question sheet")
struct CleanQuestionSheetViewTests {
    private func tree(_ items: [Item], moveToTrash: Bool = true) async -> AccessibilityTree {
        let app = await FakeApp().scannedApp()
        let results = items.map { ItemResult($0, kilobytes: 1_000_000) }
        let pending = PendingClean(items: items, stage: .confirm, rows: [Item: ScanRow](measured: results))
        let sheet = CleanQuestionSheetView(
            pending: pending,
            question: CleanQuestion(pending, moveToTrash: moveToTrash),
        )
        return AccessibilityTree(sheet.environment(models: app), width: CleanQuestionSheetView.width, height: 400)
    }

    @Test
    func `VoiceOver reads a line as one: what goes, its size and what comes after`() async {
        let tree = await self.tree([.derivedData, .npmCache, .homebrew])
        let texts = tree.all.map { "\($0.label)\($0.value)" }
        let size = SizeText.of(kilobytes: 1_000_000)
        #expect(texts.contains("npm cache, \(size), Downloads again when needed"))
        #expect(texts.contains("DerivedData, \(size), Rebuilds when needed"))
        #expect(texts.contains("Homebrew's old versions, \(size), Can't be put back, but nothing uses it"))
    }

    @Test(arguments: [true, false])
    func `its yes says Clean, or Delete for good`(moveToTrash: Bool) async {
        let labels = await self.tree([.derivedData], moveToTrash: moveToTrash).all.map(\.label)
        #expect(labels.contains("Cancel"))
        #expect(labels.contains("Clean") == moveToTrash)
        #expect(labels.contains("Delete") == !moveToTrash)
    }
}
