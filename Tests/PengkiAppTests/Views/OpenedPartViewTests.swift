import SwiftUI
import Testing
@testable import PengkiApp
@testable import PengkiKit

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
        // 21 days after the project was built.
        self.app.tick(now: Date(timeIntervalSince1970: 1_795_024_000))
        self.app.marks.setMarked(.folder("/dd/P2"), of: .derivedData, true)
        self.open(.folder("/dd/P8"), of: .derivedData)
        let tree = self.inspector()

        let line = try #require(tree.all.first { $0.label == "AVeryLongFolderName-8" })
        #expect(line.value == "6.0 GB, built 3 weeks ago, Opened from Biggest things, not marked")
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

    /// One tick cleans both, as they are in the rest of DerivedData.
    @Test
    func `of two kept folders in the rest of DerivedData, only the opened one says so`() {
        let folders = ["/dd/SourcePackages", "/dd/Tools"]
        let result = ItemResult(
            item: .derivedData,
            paths: ["/dd"],
            kilobytes: 8192,
            location: "",
            derivedData: DerivedDataBreakdown(
                otherKilobytes: 8192,
                otherFolders: Dictionary(uniqueKeysWithValues: folders.map { ($0, 4096) }),
            ),
            kept: folders.map { KeptFolder(path: $0, repository: "\($0)/parser", kilobytes: 4096) },
        )
        for (opened, other) in [("SourcePackages", "Tools"), ("Tools", "SourcePackages")] {
            self.open(.folder("/dd/\(opened)"), of: .derivedData)
            for isMarked in [false, true] {
                self.app.marks.setMarked(.other, of: .derivedData, isMarked)
                let tree = self.inspector([result])
                #expect(self.pointedOut(in: tree) == 1)
                let mark = isMarked ? "marked" : "not marked"
                let values = [opened, other].map { name in tree.all.first { $0.label == name }?.value ?? "" }
                #expect(values[0].hasSuffix("Opened from Biggest things: \(opened), \(mark)"))
                #expect(values[1].hasSuffix("/dd/\(other), \(mark)"))
            }
        }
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

    @Test(arguments: [Item.swiftpmBuilds, .toolCaches, .cargoBuilds])
    func `a clean of the whole item points nothing out in any of its lists, and Put Back does again`(item: Item) {
        let folders = ["/w/ferris/target", "/w/site/target"]
        let result = ItemResult(
            item: item,
            paths: folders,
            kilobytes: 8,
            location: "",
            folderKilobytes: item == .toolCaches ? nil : ["/w/ferris/target": 6, "/w/site/target": 2],
            kept: item == .cargoBuilds
                ? [KeptFolder(path: folders[0], repository: folders[0], kilobytes: 6)]
                : nil,
        )
        self.open(.folder(folders[0]), of: item)
        #expect(self.pointedOut(in: self.inspector([result])) == 1)
        self.app.scan.finishCleaning(item, outcome: CleanOutcome(item: item, mode: .trash))
        #expect(self.pointedOut(in: self.inspector([])) == 0)
        self.app.scan.putBack(item)
        #expect(self.pointedOut(in: self.inspector([])) == 1)
    }

    @Test
    func `the only path left is listed once while it is pointed out, and not otherwise`() {
        let path = "/caches/CocoaPods"
        let result = ItemResult(item: .toolCaches, paths: [path], kilobytes: 1, location: "CocoaPods in /caches")
        func paths() -> Int {
            self.inspector([result]).all.count { $0.value == path || $0.label == path }
        }
        self.app.overview.select(.toolCaches)
        #expect(paths() == 0)
        self.open(.folder(path), of: .toolCaches)
        #expect(paths() == 1)
        #expect(self.pointedOut(in: self.inspector([result])) == 1)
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

    /// Folders of a build item, the first the biggest, so the last is the
    /// line right after the five shown: under the button, before a scroll. Each
    /// path fits on one line until a scroll bar takes room.
    private let folders = (0..<12).map { "/w/client/2026/project-\($0)/node_modules" }

    /// The inspector with the last of the folders opened.
    private func openedLast(in inspector: some View = ItemInspectorView(), height: CGFloat) -> AccessibilityTree {
        self.open(.folder(self.folders[11]), of: .nodeModules)
        self.app.showResults([ItemResult(
            item: .nodeModules,
            paths: self.folders,
            kilobytes: 780,
            location: "node_modules next to a package.json, in project folders",
            folderKilobytes: Dictionary(uniqueKeysWithValues: self.folders.enumerated().map { ($1, Int64(120 - $0)) }),
        )])
        return AccessibilityTree(
            inspector.environment(models: self.app),
            width: WindowLayout.inspectorWidth,
            height: height,
        )
    }

    private func openedLine(in tree: AccessibilityTree) -> CGRect? {
        tree.all.first { $0.value.contains("Opened from Biggest things") }?.frame
    }

    /// Whether all of the opened line shows, over the button.
    private func showsOpenedLine(in tree: AccessibilityTree) -> Bool {
        guard let line = self.openedLine(in: tree),
              let button = tree.all.first(where: { $0.label.hasPrefix("Clean") })?.frame
        else {
            return false
        }

        return line.height > 40 && line.minY >= button.maxY && line.maxY <= tree.root.frame.maxY
    }

    /// Looks until `isMet` holds: a scroll and a layout land on a later pass,
    /// and nothing tells when. Only one that never comes takes every look. A
    /// clock could run out between two of them, as each waits its turn with
    /// the other tests.
    private func comesTrue(_ isMet: () -> Bool) async throws -> Bool {
        for _ in 0..<3000 {
            if isMet() {
                return true
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        return false
    }

    @Test(arguments: [500, 640, 800])
    func `the opened folder comes whole into view, over the button`(height: CGFloat) async throws {
        let tree = self.openedLast(height: height)
        #expect(try await self.comesTrue { self.showsOpenedLine(in: tree) })
    }

    /// A Mac whose bars always show may say so only after the scroll.
    @Test(arguments: [500, 640])
    func `the opened folder stays in view when scroll bars then take room and its lines wrap`(
        height: CGFloat,
    ) async throws {
        let room = ScrollBarRoom()
        let tree = self.openedLast(in: ScrollBarRoomView(room: room), height: height)
        #expect(try await self.comesTrue { self.showsOpenedLine(in: tree) })
        let before = try #require(self.openedLine(in: tree)).height

        // In the turn it scrolls, SwiftUI holds the line there by itself.
        await Task.yield()
        room.take()
        #expect(try await self.comesTrue { (self.openedLine(in: tree)?.height ?? 0) > before })
        #expect(try await self.comesTrue { self.showsOpenedLine(in: tree) })
    }
}
