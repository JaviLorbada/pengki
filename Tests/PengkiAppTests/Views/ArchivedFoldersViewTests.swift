import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// The build folders with an Xcode archive, where the others are.
@MainActor
@Suite("Folders with an archive")
struct ArchivedFoldersViewTests {
    private let app = FakeApp().app()
    private let builds = ArchivedBuilds()
    private let size = SizeText.of(kilobytes: 1024)

    @Test
    func `one is listed with the others, unticked, with a badge and why it isn't counted`() throws {
        self.app.showResults([self.builds.result()])
        let tree = AccessibilityTree(ItemInspectorView().environment(models: self.app), width: 320, height: 1400)
        let line = try #require(tree.all.first { $0.label == "Atlas" })
        #expect(line.value.hasPrefix("\(self.size), has an archive, "))
        #expect(line.value.hasSuffix(", not marked"))
        #expect(tree.all.contains { $0.value.hasPrefix("A folder with an Xcode archive isn't counted") })
        #expect(!tree.all.contains { $0.value.hasPrefix("A folder that changed") })

        line.press()
        #expect(self.app.marks.markedParts(of: .xcodeBuilds) == [.folder(self.builds.atlas)])
        #expect(tree.all.contains { $0.label == "Clean 1 folder, \(self.size)" })
    }

    @Test
    func `the row says how much isn't counted, and why when it has nothing else`() {
        func spoken(_ result: ItemResult) -> (value: String, status: StatusColor) {
            let row = ScanRow(item: .xcodeBuilds, state: .measured, result: result)
            let lastUse = LastUse(row: row, running: [], now: .now, unusedAfter: 30)
            return (
                SpokenRow(row, marked: false, warning: nil, lastUse: lastUse.text).value,
                StatusColor(lastUse: lastUse.recency),
            )
        }
        #expect(spoken(self.builds.result(kite: 0))
            == ("nothing to clean, has an archive, \(self.size) not counted", .caution))
        #expect(spoken(self.builds.result()).value
            == "\(SizeText.of(kilobytes: 3072)), \(self.size) more not counted, not marked")
    }
}
