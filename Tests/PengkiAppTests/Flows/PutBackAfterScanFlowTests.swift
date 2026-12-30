import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Put Back once a scan has replaced the rows a clean changed, with the real
/// models on a fake home.
@MainActor
@Suite("Put Back after another scan, end to end")
struct PutBackAfterScanFlowTests {
    private let fake = FakeApp()

    /// A node_modules folder in each project, by path.
    private func scanned(_ projects: [String] = ["api", "web"]) async throws -> (AppCoordinator, folders: [String]) {
        for project in projects {
            self.fake.write(64, to: "Workspace/\(project)/node_modules")
            self.write("{}", to: "Workspace/\(project)/package.json")
        }
        let app = await self.fake.scannedApp(projectFolders: "\(self.fake.home.path)/Workspace")
        let folders = try #require(app.scan.rows[.nodeModules]?.result?.paths)
        try #require(folders.count == projects.count)
        return (app, folders)
    }

    private func write(_ text: String, to file: String) {
        FileManager.default.createFile(atPath: "\(self.fake.home.path)/\(file)", contents: Data(text.utf8))
    }

    private func clean(_ item: Item, in app: AppCoordinator) async {
        await app.cleaning.requestClean([item])
        await Condition { app.scan.rows[item]?.state == .cleaned && !app.scan.isCleaning }.met()
    }

    private func clean(_ folder: String, of item: Item, in app: AppCoordinator) async {
        app.marks.setMarked(.folder(folder), of: item, true)
        await app.cleaning.requestCleanParts(of: item)
        await Condition { app.marks.markedParts(of: item).isEmpty && !app.scan.isCleaning }.met()
    }

    private func exist(_ folders: [String]) -> [Bool] {
        folders.map { FileManager.default.fileExists(atPath: "\($0)/blob") }
    }

    private func putBackFirst(_ item: Item, in app: AppCoordinator) async throws {
        try await app.cleaning.putBack(#require(app.cleaning.earlierCleans(of: item).first), of: item)
    }

    @Test(arguments: [ScanOptions.interactive, .daily])
    func `an item cleaned whole comes back after a scan, whoever started it`(_ options: ScanOptions) async throws {
        let (app, folders) = try await self.scanned()
        let before = app.scan.rows[.nodeModules]?.result
        await self.clean(.nodeModules, in: app)
        app.scan.scan(options)
        await Condition { !app.scan.isScanTaskRunning }.met()

        let clean = try #require(app.cleaning.earlierCleans(of: .nodeModules).first)
        let size = SizeText.of(kilobytes: before?.kilobytes ?? 0)
        #expect(clean.sentence == "Moved 2 folders to the Trash earlier, \(size).")
        await app.cleaning.putBack(clean, of: .nodeModules)
        #expect(self.exist(folders) == [true, true])
        #expect(app.scan.rows[.nodeModules]?.result == before)
        #expect(app.scan.rows[.nodeModules]?.state == .measured)
        #expect(app.cleaning.trashedThisSession == 0)
        #expect(app.cleaning.earlierCleans(of: .nodeModules).isEmpty)
        #expect(app.cleaning.cleanNotice == nil)
        #expect(app.scan.canBeginCleaning)
    }

    @Test
    func `it stays through several scans, and through one stopped before its end`() async throws {
        let (app, folders) = try await self.scanned()
        await self.clean(.nodeModules, in: app)
        await app.scan.scanAndWait()
        await app.scan.scanAndWait()
        app.scan.scan()
        app.scan.stopScan()
        await Condition { !app.scan.isScanTaskRunning }.met()

        #expect(app.cleaning.earlierCleans(of: .nodeModules).count == 1)
        try await self.putBackFirst(.nodeModules, in: app)
        #expect(self.exist(folders) == [true, true])
        #expect(app.scan.rows[.nodeModules]?.result?.paths == folders)
    }

    @Test
    func `once the Trash was emptied it says so, and offers it no more`() async throws {
        let (app, folders) = try await self.scanned()
        await self.clean(.nodeModules, in: app)
        await app.scan.scanAndWait()
        let trash = "\(self.fake.home.root)/Trash"
        for name in try FileManager.default.contentsOfDirectory(atPath: trash) {
            try FileManager.default.removeItem(atPath: "\(trash)/\(name)")
        }

        try await self.putBackFirst(.nodeModules, in: app)
        #expect(app.cleaning.cleanNotice == .notPutBack([], missing: folders.map(app.scan.tilde)))
        #expect(app.cleaning.earlierCleans(of: .nodeModules).isEmpty)
        #expect(app.overview.earlierCleansNote == nil)
        #expect(app.cleaning.trashedThisSession > 0, "it did go to the Trash")
    }

    @Test
    func `a folder made again stays, the other comes back, and the first can once its place is free`() async throws {
        let (app, folders) = try await self.scanned()
        await self.clean(.nodeModules, in: app)
        FileManager.default.makeFolder(folders[0])
        FileManager.default.createFile(atPath: "\(folders[0])/new", contents: Data(count: 4096))
        await app.scan.scanAndWait()

        try await self.putBackFirst(.nodeModules, in: app)
        #expect(self.exist(folders) == [false, true])
        #expect(FileManager.default.fileExists(atPath: "\(folders[0])/new"))
        #expect(app.cleaning.cleanNotice == .notPutBack([], replaced: [app.scan.tilde(folders[0])]))
        let row = try #require(app.scan.rows[.nodeModules]?.result)
        #expect(row.paths == folders, "the new one and the one that came back")
        #expect(row.kilobytes == row.folderKilobytes?.values.reduce(0, +))
        #expect(app.cleaning.trashedThisSession == row.folderKilobytes?[folders[1]], "one of two is still there")

        try FileManager.default.removeItem(atPath: folders[0])
        try await self.putBackFirst(.nodeModules, in: app)
        #expect(self.exist(folders) == [true, true])
        #expect(app.cleaning.trashedThisSession == 0)
        #expect(app.cleaning.earlierCleans(of: .nodeModules).isEmpty)
    }

    @Test
    func `an item cleaned twice has a Put Back for each, the last first, and each returns its own`() async throws {
        let (app, folders) = try await self.scanned(["web"])
        await self.clean(.nodeModules, in: app)
        self.fake.write(128, to: "Workspace/web/node_modules")
        await app.scan.scanAndWait()
        await self.clean(.nodeModules, in: app)
        await app.scan.scanAndWait()

        let cleans = app.cleaning.earlierCleans(of: .nodeModules)
        #expect(cleans.map { $0.kilobytes(of: $0.folders) > 100 } == [true, false])
        try await app.cleaning.putBack(#require(cleans.last), of: .nodeModules)
        let blob = try FileManager.default.attributesOfItem(atPath: "\(folders[0])/blob")
        #expect(blob[.size] as? Int == 64 * 1024)
        #expect(app.cleaning.earlierCleans(of: .nodeModules).map(\.id) == [cleans[0].id])
    }

    @Test
    func `one from before the scan comes back beside what was cleaned since, which stays to put back`() async throws {
        let (app, folders) = try await self.scanned(["api", "docs", "web"])
        await self.clean(folders[0], of: .nodeModules, in: app)
        await app.scan.scanAndWait()
        await self.clean(folders[1], of: .nodeModules, in: app)

        try await self.putBackFirst(.nodeModules, in: app)
        #expect(self.exist(folders) == [true, false, true])
        #expect(app.scan.rows[.nodeModules]?.result?.paths == [folders[0], folders[2]])
        try await self.putBackFirst(.nodeModules, in: app)
        #expect(self.exist(folders) == [true, true, true])
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test
    func `a project of DerivedData waits for the folder it was in, which went after it`() async throws {
        let derivedData = "Library/Developer/Xcode/DerivedData"
        let atlas = self.fake.write(32, to: "\(derivedData)/Atlas-abc")
        self.write("""
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict><key>WorkspacePath</key>\
        <string>\(self.fake.home.path)/Workspace/Atlas/Atlas.xcodeproj</string></dict></plist>
        """, to: "\(derivedData)/Atlas-abc/info.plist")
        let rest = self.fake.write(64, to: "\(derivedData)/ModuleCache.noindex")
        let app = await self.fake.scannedApp()
        let project = try #require(app.scan.rows[.derivedData]?.result?.derivedData?.projects.first?.folder)
        await self.clean(project, of: .derivedData, in: app)
        await app.scan.scanAndWait()
        await self.clean(.derivedData, in: app)
        #expect(app.cleaning.earlierCleans(of: .derivedData).isEmpty, "the rest has its own Put Back first")
        await app.scan.scanAndWait()

        #expect(app.cleaning.earlierCleans(of: .derivedData).count == 1)
        try await self.putBackFirst(.derivedData, in: app)
        #expect(self.exist([atlas, rest]) == [false, true])
        try await self.putBackFirst(.derivedData, in: app)
        #expect(self.exist([atlas, rest]) == [true, true])
        #expect(app.scan.rows[.derivedData]?.result?.derivedData?.projects.map(\.folder) == [project])
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test
    func `a folder Xcode didn't make comes back to its own list, not to what Clean takes`() async throws {
        self.fake.write(64, to: "Developer/ModuleCache.noindex")
        let notes = self.fake.write(32, to: "Developer/Notes")
        let app = await self.fake.scannedApp(derivedData: "\(self.fake.home.path)/Developer")
        let before = try #require(app.scan.rows[.derivedData]?.result)
        try app.marks.setMarked(#require(before.unrecognized?.first), of: .derivedData, true)
        await app.cleaning.requestCleanParts(of: .derivedData)
        await Condition { app.cleaning.pendingClean != nil }.met()
        try await app.cleaning.confirmClean(#require(app.cleaning.pendingClean))
        await app.scan.scanAndWait()

        #expect(app.cleaning
            .earlierCleans(of: .derivedData)
            .map(\.sentence) == ["Moved 1 folder to the Trash earlier."])
        try await self.putBackFirst(.derivedData, in: app)
        #expect(self.exist([notes]) == [true])
        #expect(app.scan.rows[.derivedData]?.result == before)
    }

    @Test
    func `what was deleted for good is never offered`() async throws {
        let (app, _) = try await self.scanned()
        app.cleaning.moveToTrash = false
        await app.cleaning.requestClean([.nodeModules])
        await Condition { app.cleaning.pendingClean != nil }.met()
        try await app.cleaning.confirmClean(#require(app.cleaning.pendingClean))
        await app.scan.scanAndWait()
        #expect(app.cleaning.earlierCleans(of: .nodeModules).isEmpty)
    }

    /// What the item's row offers in the list, as VoiceOver finds it.
    private func row(_ item: Item, in app: AppCoordinator) throws -> AccessibilityElement {
        let tree = AccessibilityTree(OverviewContentView().environment(models: app), width: 900, height: 1100)
        let label = try SpokenRow(#require(app.scan.rows[item]), marked: false, warning: nil).label
        return try #require(tree.all.first { $0.label == label })
    }

    @Test
    func `a row with nothing left offers Put Back in place of Clean, the last clean first`() async throws {
        let (app, folders) = try await self.scanned(["web"])
        await self.clean(.nodeModules, in: app)
        self.fake.write(128, to: "Workspace/web/node_modules")
        await app.scan.scanAndWait()
        await self.clean(.nodeModules, in: app)
        await app.scan.scanAndWait()

        let row = try self.row(.nodeModules, in: app)
        try #require(row.actions == ["Put Back"])
        row.perform("Put Back")
        await Condition { app.scan.rows[.nodeModules]?.isLive == true && !app.scan.isCleaning }.met()
        let blob = try FileManager.default.attributesOfItem(atPath: "\(folders[0])/blob")
        #expect(blob[.size] as? Int == 128 * 1024)
        #expect(app.cleaning.earlierCleans(of: .nodeModules).count == 1, "the inspector keeps the first")
    }

    @Test
    func `a row with something new keeps Clean, and says there is some to put back`() async throws {
        let (app, _) = try await self.scanned(["web"])
        await self.clean(.nodeModules, in: app)
        self.fake.write(128, to: "Workspace/web/node_modules")
        await app.scan.scanAndWait()

        let row = try self.row(.nodeModules, in: app)
        #expect(row.actions == ["Mark", "Clean"])
        #expect(row.value.contains("some to put back"))
    }

    @Test(arguments: [[Item.nodeModules, .npmCache], [.npmCache, .nodeModules]])
    func `a button above the list goes to the last item cleaned, until all is back`(_ items: [Item]) async throws {
        self.fake.write(64, to: ".npm/_cacache")
        let (app, _) = try await self.scanned()
        // As wide as the center panel is in the narrowest window.
        let tree = AccessibilityTree(OverviewContentView().environment(models: app), width: 440, height: 1100)
        let button = { tree.all.first { $0.label.hasSuffix("from earlier can be put back") } }
        for item in items {
            await self.clean(item, in: app)
        }
        #expect(button() == nil, "the rows themselves say so until a scan")
        await app.scan.scanAndWait()

        let shown = try #require(button())
        #expect(shown.role == "AXButton")
        shown.press()
        #expect(app.overview.selection == items.last)
        for item in items {
            try await self.putBackFirst(item, in: app)
        }
        #expect(button() == nil)
    }

    @Test
    func `the inspector has the button, off while the scan runs`() async throws {
        let (app, _) = try await self.scanned()
        await self.clean(.nodeModules, in: app)
        app.overview.select(.nodeModules)
        let inspector = AccessibilityTree(ItemInspectorView().environment(models: app), width: 320, height: 1400)
        let isOn = { inspector.all.filter { $0.label == "Put Back" }.map(\.isEnabled) }
        #expect(isOn() == [true])
        app.scan.scan()
        #expect(isOn() == [false])
        await Condition { !app.scan.isScanTaskRunning }.met()
        #expect(isOn() == [true])
    }
}
