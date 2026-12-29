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

    @Test(arguments: ["/dd/Atlas", "/dd/SymbolCache.noindex"])
    func `once the folder is gone, by a clean or a new scan, nothing is pointed out, the rest neither`(gone: String) {
        let before = ItemResult(
            item: .derivedData,
            paths: ["/dd"],
            kilobytes: 9,
            location: "",
            derivedData: DerivedDataBreakdown(
                otherKilobytes: 5,
                otherFolders: ["/dd/SymbolCache.noindex": 2, "/dd/Index.noindex": 3],
                projects: [DerivedDataProject(
                    name: "Atlas/Atlas",
                    status: .gone,
                    kilobytes: 4,
                    folder: "/dd/Atlas",
                    workspacePath: "/w/Atlas",
                )],
            ),
        )
        func pointedOut(_ result: ItemResult) -> Int {
            self.pointedOut(in: self.inspector([result]))
        }
        self.open(.folder(gone), of: .derivedData)
        #expect(pointedOut(before) == 1)
        let after = before.removing([.folder(gone)])
        #expect(after.kilobytes(of: .other) > 0, "Other is still listed")
        #expect(pointedOut(after) == 0)
        #expect(pointedOut(before) == 1, "put back")
    }

    /// How many lines say where they were opened from.
    private func pointedOut(in tree: AccessibilityTree) -> Int {
        tree.all.count { ($0.label + $0.value).contains("Opened from") }
    }

    @Test
    func `in a custom DerivedData location a project is pointed out by its size, not among the paths too`() throws {
        let projects = ["Atlas", "Kite"].map { name in
            DerivedDataProject(
                name: "\(name)/\(name)",
                status: .gone,
                kilobytes: 4,
                folder: "/dd/\(name)",
                workspacePath: "/w/\(name)",
            )
        }
        self.open(.folder("/dd/Atlas"), of: .derivedData)
        let tree = self.inspector([ItemResult(
            item: .derivedData,
            paths: projects.map(\.folder),
            kilobytes: 8,
            location: "/dd",
            derivedData: DerivedDataBreakdown(projects: projects),
        )])
        #expect(self.pointedOut(in: tree) == 1)
        let line = try #require(tree.all.first { $0.label == "Atlas" })
        #expect(line.value.contains("Opened from Biggest things"))
        for path in ["/dd/Atlas", "/dd/Kite"] {
            #expect(tree.all.contains { $0.value == path || $0.label == path }, "Where lists both as before")
        }
    }
}
