import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Put Back after several cleans of one item since the scan, with the real
/// models on a fake home.
@MainActor
@Suite("Put Back after several cleans, end to end")
struct PutBackFlowTests {
    private let fake = FakeApp()

    /// Two node_modules folders, by path.
    private func scanned() async throws -> (AppCoordinator, before: ItemResult, folders: [String]) {
        for project in ["api", "web"] {
            self.fake.write(64, to: "Workspace/\(project)/node_modules")
            FileManager.default.createFile(
                atPath: "\(self.fake.home.path)/Workspace/\(project)/package.json",
                contents: Data(),
            )
        }
        let app = await self.fake.scannedApp(projectFolders: "\(self.fake.home.path)/Workspace")
        let before = try #require(app.scan.rows[.nodeModules]?.result)
        try #require(before.paths.count == 2)
        return (app, before, before.paths)
    }

    private func clean(_ folder: String, in app: AppCoordinator) async {
        app.marks.setMarked(.folder(folder), of: .nodeModules, true)
        await app.cleaning.requestCleanParts(of: .nodeModules)
        // Deleting for good asks first.
        await Condition { app.cleaning.pendingClean != nil || app.marks.markedParts(of: .nodeModules).isEmpty }.met()
        if let pending = app.cleaning.pendingClean {
            await app.cleaning.confirmClean(pending)
        }
        await Condition { app.marks.markedParts(of: .nodeModules).isEmpty && !app.scan.isCleaning }.met()
    }

    private func exist(_ folders: [String]) -> [Bool] {
        folders.map { FileManager.default.fileExists(atPath: $0) }
    }

    @Test
    func `what each clean put in the Trash is told together and comes back together`() async throws {
        let (app, before, folders) = try await self.scanned()
        await self.clean(folders[0], in: app)
        await self.clean(folders[1], in: app)
        #expect(self.exist(folders) == [false, false])
        #expect(app.cleaning.lastPartsClean(of: .nodeModules)?.summary == "2 folders")
        #expect(app.cleaning.lastPartsClean(of: .nodeModules)?.kilobytes == before.kilobytes)

        await app.cleaning.putBackParts(of: .nodeModules)
        #expect(self.exist(folders) == [true, true])
        #expect(app.scan.rows[.nodeModules]?.result == before)
        #expect(app.cleaning.trashedThisSession == 0)
        #expect(app.cleaning.lastPartsClean(of: .nodeModules) == nil)
    }

    @Test
    func `a clean that deletes for good leaves an earlier one to put back`() async throws {
        let (app, _, folders) = try await self.scanned()
        await self.clean(folders[0], in: app)
        app.cleaning.moveToTrash = false
        await self.clean(folders[1], in: app)
        #expect(self.exist(folders) == [false, false])

        await app.cleaning.putBackParts(of: .nodeModules)
        #expect(self.exist(folders) == [true, false])
        #expect(app.scan.rows[.nodeModules]?.result?.paths == [folders[0]])
    }

    @Test
    func `a folder cleaned before the rest of its item can come back after the rest does`() async throws {
        let (app, before, folders) = try await self.scanned()
        await self.clean(folders[0], in: app)
        await app.cleaning.requestClean([.nodeModules])
        await Condition { app.scan.rows[.nodeModules]?.state == .cleaned && !app.scan.isCleaning }.met()

        await app.cleaning.putBack(.nodeModules)
        #expect(self.exist(folders) == [false, true])
        await app.cleaning.putBackParts(of: .nodeModules)
        #expect(self.exist(folders) == [true, true])
        #expect(app.scan.rows[.nodeModules]?.result == before)
    }

    /// The inspector's Put Back buttons, with node_modules selected.
    private func putBackButtons(_ app: AppCoordinator) -> [AccessibilityElement] {
        app.overview.select(.nodeModules)
        let tree = AccessibilityTree(ItemInspectorView().environment(models: app), width: 320, height: 1400)
        return tree.all.filter { $0.label == "Put Back" }
    }

    @Test
    func `a folder in the Trash can come back after the rest of its item was deleted for good`() async throws {
        let (app, _, folders) = try await self.scanned()
        await self.clean(folders[0], in: app)
        app.cleaning.moveToTrash = false
        await app.cleaning.requestClean([.nodeModules])
        await Condition { app.cleaning.pendingClean != nil }.met()
        try await app.cleaning.confirmClean(#require(app.cleaning.pendingClean))
        #expect(self.exist(folders) == [false, false])
        #expect(app.scan.rows[.nodeModules]?.state == .cleaned)
        #expect(self.putBackButtons(app).count == 1)

        await app.cleaning.putBackParts(of: .nodeModules)
        #expect(self.exist(folders) == [true, false])
        #expect(app.scan.rows[.nodeModules]?.state == .measured)
        #expect(app.scan.rows[.nodeModules]?.result?.paths == [folders[0]])
        #expect(app.scan.rows[.nodeModules]?.kilobytes == app.scan.rows[.nodeModules]?.result?
            .folderKilobytes?[folders[0]])
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test
    func `a project in the Trash can come back after the rest of DerivedData was deleted for good`() async throws {
        let derivedData = "Library/Developer/Xcode/DerivedData"
        for project in ["Atlas", "Fieldwork"] {
            let folder = self.fake.write(32, to: "\(derivedData)/\(project)-abc")
            FileManager.default.createFile(
                atPath: "\(folder)/info.plist",
                contents: Data("""
                <?xml version="1.0" encoding="UTF-8"?>
                <plist version="1.0"><dict><key>WorkspacePath</key>\
                <string>\(self.fake.home.path)/Workspace/\(project)/\(project).xcodeproj</string></dict></plist>
                """.utf8),
            )
        }
        let app = await self.fake.scannedApp()
        let folder = try #require(app.scan.rows[.derivedData]?.result?.paths.first)
        let atlas = "\(folder)/Atlas-abc"
        let kilobytes = app.scan.rows[.derivedData]?.result?.kilobytes(of: .folder(atlas))
        app.marks.setMarked(.folder(atlas), of: .derivedData, true)
        await app.cleaning.requestCleanParts(of: .derivedData)
        await Condition { app.cleaning.lastPartsClean(of: .derivedData) != nil && !app.scan.isCleaning }.met()

        app.cleaning.moveToTrash = false
        await app.cleaning.requestClean([.derivedData])
        await Condition { app.cleaning.pendingClean != nil }.met()
        try await app.cleaning.confirmClean(#require(app.cleaning.pendingClean))
        #expect(app.scan.rows[.derivedData]?.state == .cleaned)
        // It goes as one folder, the one the project was in.
        #expect(self.exist([folder]) == [false])

        await app.cleaning.putBackParts(of: .derivedData)
        #expect(app.cleaning.cleanNotice == nil)
        #expect(self.exist(["\(atlas)/blob", "\(folder)/Fieldwork-abc"]) == [true, false])
        #expect(app.scan.rows[.derivedData]?.state == .measured)
        #expect(app.scan.rows[.derivedData]?.kilobytes == kilobytes)
        #expect(app.scan.rows[.derivedData]?.result?.derivedData?.projects.map(\.folder) == [atlas])
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test
    func `while the rest of its item is in the Trash, only the item has a Put Back`() async throws {
        let (app, _, folders) = try await self.scanned()
        await self.clean(folders[0], in: app)
        await app.cleaning.requestClean([.nodeModules])
        await Condition { app.scan.rows[.nodeModules]?.state == .cleaned && !app.scan.isCleaning }.met()
        #expect(self.putBackButtons(app).count == 1)

        // The item's own comes first, or its size would count twice.
        await app.cleaning.putBackParts(of: .nodeModules)
        #expect(self.exist(folders) == [false, false])
        #expect(app.scan.rows[.nodeModules]?.canPutBack == true)
    }

    @Test
    func `a folder that couldn't go at first counts once it does, and both come back`() async throws {
        let (app, before, folders) = try await self.scanned()
        // A folder no one can write to can't move to another one.
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folders[0])
        for folder in folders {
            app.marks.setMarked(.folder(folder), of: .nodeModules, true)
        }
        await app.cleaning.requestCleanParts(of: .nodeModules)
        await Condition { app.cleaning.cleanNotice != nil }.met()
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folders[0])
        #expect(self.exist(folders) == [true, false])

        await self.clean(folders[0], in: app)
        #expect(app.cleaning.lastPartsClean(of: .nodeModules)?.summary == "2 folders")
        await app.cleaning.putBackParts(of: .nodeModules)
        #expect(self.exist(folders) == [true, true])
        #expect(app.scan.rows[.nodeModules]?.result == before)
    }

    @Test
    func `a folder made again since it went stays when it is ticked before a scan`() async throws {
        let (app, _, folders) = try await self.scanned()
        await self.clean(folders[0], in: app)
        try FileManager.default.createDirectory(atPath: folders[0], withIntermediateDirectories: true)

        app.marks.setMarked(.folder(folders[0]), of: .nodeModules, true)
        app.marks.setMarked(.folder(folders[1]), of: .nodeModules, true)
        await app.cleaning.requestCleanParts(of: .nodeModules)
        await Condition {
            !app.marks.markedParts(of: .nodeModules).contains(.folder(folders[1])) && !app.scan.isCleaning
        }.met()
        #expect(self.exist(folders) == [true, false])
        // So no two in the Trash came from one place.
        let removed = app.cleaning.lastPartsClean(of: .nodeModules)?.outcome.outcome.removed
        #expect(removed?.map(\.original) == folders)
    }
}
