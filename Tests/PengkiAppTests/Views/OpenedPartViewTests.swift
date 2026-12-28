import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat
import PengkiKit
import Testing
@testable import PengkiApp

/// What the inspector says of the part opened from the biggest things.
@MainActor
@Suite("Opened part in the inspector")
struct OpenedPartViewTests {
    private let app = FakeApp().app()

    private func inspector(_ results: [ItemResult] = sampleResults) -> AccessibilityTree {
        self.app.showResults(results)
        return AccessibilityTree(ItemInspectorView().environment(models: self.app), width: 320, height: 1400)
    }

    private func open(_ part: ItemPart, of item: Item) {
        self.app.biggestThings.onOpen?(.item(item, part))
    }

    @Test
    func `a project past the five largest is listed, and says it isn't ticked while another is`() throws {
        self.app.marks.setMarked(.folder("/dd/P2"), of: .derivedData, true)
        self.open(.folder("/dd/P8"), of: .derivedData)
        let tree = self.inspector()

        let line = try #require(tree.all.first { $0.label == "AVeryLongFolderName-8" })
        #expect(line.value == "6.0 GB, built 2026-10-28, Opened from Biggest things, not marked")
        #expect(tree.all.contains { $0.label == "2 more projects" })
        // No tick changed, and Clean still says what it takes.
        #expect(self.app.marks.markedParts(of: .derivedData) == [.folder("/dd/P2")])
        #expect(tree.all.contains { $0.label == "Clean 1 project, 24.1 GB" })
        #expect(tree.all.count(where: { $0.value.contains("Opened from") }) == 1)
    }

    @Test
    func `a kept folder says so on its own line`() throws {
        let ferris = "/w/ferris/target"
        self.open(.folder(ferris), of: .cargoBuilds)
        let tree = self.inspector([ItemResult(
            item: .cargoBuilds,
            paths: [ferris],
            kilobytes: 8192,
            location: "",
            folderKilobytes: [ferris: 8192],
            kept: [KeptFolder(path: ferris, repository: ferris, kilobytes: 8192)],
        )])
        let line = try #require(tree.all.first { $0.label == "ferris" })
        #expect(line.value.hasSuffix("Opened from Biggest things, not marked"))
    }

    @Test
    func `a folder of an item without lines is among its paths, past the first 8 too`() {
        let paths = (10..<20).map { "/caches/Tool\($0)" }
        self.open(.folder(paths[9]), of: .toolCaches)
        let tree = self.inspector([ItemResult(item: .toolCaches, paths: paths, kilobytes: 10, location: "")])
        #expect(tree.all.contains { $0.value == paths[9] || $0.label == paths[9] })
        #expect(tree.all.contains { $0.label == "and 1 more" })
    }
}
