import Dispatch
import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

// A clean from the question to the folders gone, with the real models the
// coordinator builds, on a fake home: the Trash is a folder in the temp
// folder, and Xcode and Simulator are fakes. CleaningModel's own decisions
// are tested with fakes in its own file; these check the pieces together.

/// The disk as it is, except that deleting removes nothing: it reports 32 KB
/// gone, then waits until the test lets it go.
final class HeldDelete: FileSystemAccess {
    private let release = DispatchSemaphore(value: 0)
    private let disk = LiveFileSystem()

    func childNames(_ directory: String) -> [String] { self.disk.childNames(directory) }
    func isDirectory(_ path: String) -> Bool { self.disk.isDirectory(path) }
    func isSymlink(_ path: String) -> Bool { self.disk.isSymlink(path) }
    func exists(_ path: String) -> Bool { self.disk.exists(path) }
    func modificationTime(_ path: String) -> Int { self.disk.modificationTime(path) }
    func birthTime(_ path: String) -> Int { self.disk.birthTime(path) }
    func contents(of path: String) -> Data? { self.disk.contents(of: path) }

    func remove(_ path: String, progress: @escaping @Sendable (Int64) -> Void) throws {
        progress(32 * 1024)
        self.release.wait()
    }

    func letGo() {
        self.release.signal()
    }
}

@MainActor
@Suite("Cleaning, end to end")
struct CleaningFlowTests {
    @Test
    func `with Xcode open, DerivedData asks to quit it, then Quit and Clean quits it and cleans`() async throws {
        let fake = FakeApp()
        let folder = fake.write(64, to: "Library/Developer/Xcode/DerivedData/Atlas-abc")
        let apps = FakeDeveloperApps(running: [.xcode])
        let app = await fake.scannedApp(apps: apps)
        let kilobytes = try #require(app.scan.rows[.derivedData]?.kilobytes)

        await app.cleaning.requestClean([.derivedData])
        let pending = try #require(app.cleaning.pendingClean)
        guard case .quitApps([.xcode]) = pending.stage else {
            Issue.record("expected to be asked to quit Xcode")
            return
        }

        #expect(FileManager.default.fileExists(atPath: folder), "nothing goes before the answer")

        await app.cleaning.quitAppsAndClean(pending)
        await Condition { app.scan.rows[.derivedData]?.state == .cleaned }.met()
        #expect(apps.asked == [[.xcode]])
        #expect(!FileManager.default.fileExists(atPath: folder))
        #expect(app.cleaning.trashedThisSession == kilobytes)
        #expect(!app.marks.marked.contains(.derivedData))
    }

    @Test
    func `a question answered after another scan ended cleans nothing, and a notice says so`() async throws {
        let fake = FakeApp()
        let projects = "\(fake.home.path)/Workspace"
        let modules = fake.write(64, to: "Workspace/web/node_modules")
        FileManager.default.createFile(atPath: "\(projects)/web/package.json", contents: Data())
        let app = await fake.scannedApp(projectFolders: projects)
        app.cleaning.moveToTrash = false
        await app.cleaning.requestClean([.nodeModules])
        await Condition { app.cleaning.pendingClean != nil }.met()
        let asked = try #require(app.cleaning.pendingClean)

        // Cloned while the question waits, so it says nothing of it.
        FileManager.default.makeFolder("\(modules)/fork/.git")
        await app.scan.scanAndWait()
        await app.cleaning.confirmClean(asked)
        #expect(FileManager.default.fileExists(atPath: "\(modules)/fork/.git"))
        #expect(app.cleaning.cleanNotice?.title == "Nothing was cleaned")
        #expect(app.scan.rows[.nodeModules]?.state == .measured)

        // Asked again, it names the repository, and a yes cleans it.
        await app.cleaning.requestClean([.nodeModules])
        await Condition { app.cleaning.pendingClean != nil }.met()
        let again = try #require(app.cleaning.pendingClean)
        #expect(again.keptNote.contains("fork"))
        await app.cleaning.confirmClean(again)
        #expect(!FileManager.default.fileExists(atPath: modules))
    }

    @Test
    func `moving to the Trash cleans at once, and Put Back brings the whole item back`() async throws {
        let fake = FakeApp()
        let folder = fake.write(64, to: ".npm/_cacache")
        let app = await fake.scannedApp()
        let kilobytes = try #require(app.scan.rows[.npmCache]?.kilobytes)

        await app.cleaning.requestClean([.npmCache])
        await Condition { app.scan.rows[.npmCache]?.state == .cleaned }.met()
        #expect(!FileManager.default.fileExists(atPath: folder))
        #expect(app.scan.rows[.npmCache]?.canPutBack == true)
        #expect(app.cleaning.trashedThisSession == kilobytes)
        #expect(app.overview.statusLine.contains("moved to Trash this session"))

        await app.cleaning.putBack(.npmCache)
        #expect(FileManager.default.fileExists(atPath: folder))
        #expect(app.scan.rows[.npmCache]?.state == .measured)
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test
    func `when one folder can't come back, only the other is on the row, and it can be tried again`() async throws {
        let fake = FakeApp()
        let remade = fake.write(64, to: "Library/Caches/CocoaPods")
        let other = fake.write(32, to: "Library/Caches/Sourcery")
        let app = await fake.scannedApp()
        let before = try #require(app.scan.rows[.toolCaches]?.result)
        await app.cleaning.requestClean([.toolCaches])
        await Condition { app.scan.rows[.toolCaches]?.state == .cleaned && !app.scan.isCleaning }.met()

        // CocoaPods makes its folder again.
        FileManager.default.makeFolder(remade)
        await app.cleaning.putBack(.toolCaches)
        #expect(app.cleaning.cleanNotice?.title == "Some folders couldn't be put back")
        #expect(FileManager.default.fileExists(atPath: "\(other)/blob"))
        let row = try #require(app.scan.rows[.toolCaches])
        #expect(row.state == .measured)
        #expect(row.result?.paths.map { URL(fileURLWithPath: $0).lastPathComponent } == ["Sourcery"])
        #expect(app.cleaning.trashedThisSession == before.kilobytes - row.kilobytes)

        try FileManager.default.removeItem(atPath: remade)
        await app.cleaning.putBackParts(of: .toolCaches)
        #expect(FileManager.default.fileExists(atPath: "\(remade)/blob"))
        #expect(app.scan.rows[.toolCaches]?.result == before)
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test
    func `an item the clean couldn't take stays marked, and Clean is ready for it again`() async throws {
        let fake = FakeApp()
        _ = fake.write(64, to: ".npm/_cacache")
        let app = await fake.scannedApp()
        app.marks.setMarked(.npmCache, true)
        // Nothing can leave .npm, so the clean takes nothing.
        let parent = "\(fake.home.path)/.npm"
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: parent)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: parent) }
        let overview = AccessibilityTree(OverviewView().environment(models: app), width: 1100, height: 800)
        let clean = { overview.all.first { $0.role == "AXButton" && $0.label.hasPrefix("Clean") } }
        #expect(clean()?.isEnabled == true)

        await app.overview.clean(.npmCache)
        await Condition { !app.scan.isCleaning }.met()
        #expect(app.scan.rows[.npmCache]?.state == .measured)
        #expect(app.marks.marked.contains(.npmCache))
        #expect(clean()?.isEnabled == true)
    }

    @Test
    func `when one of an item's folders can't go, the inspector still puts back the other`() async throws {
        let fake = FakeApp()
        let went = fake.write(64, to: "Library/Caches/CocoaPods")
        let stayed = fake.write(32, to: "Library/Caches/JetBrains/Toolbox/backup")
        let app = await fake.scannedApp()
        let before = try #require(app.scan.rows[.toolCaches]?.result)
        // Nothing can leave Toolbox.
        let parent = "\(fake.home.path)/Library/Caches/JetBrains/Toolbox"
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: parent)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: parent) }

        await app.cleaning.requestClean([.toolCaches])
        await Condition { app.cleaning.cleanNotice != nil }.met()
        #expect(!FileManager.default.fileExists(atPath: went))
        #expect(FileManager.default.fileExists(atPath: stayed))
        #expect(app.scan.rows[.toolCaches]?.result?.paths.count == 1)
        #expect(app.cleaning.trashedThisSession > 0 && app.cleaning.trashedThisSession < before.kilobytes)

        app.overview.select(.toolCaches)
        let inspector = AccessibilityTree(ItemInspectorView().environment(models: app), width: 320, height: 1400)
        try #require(inspector.all.first { $0.label == "Put Back" }).press()
        await Condition { app.scan.rows[.toolCaches]?.result == before && !app.scan.isCleaning }.met()
        #expect(FileManager.default.fileExists(atPath: went))
    }

    @Test
    func `an item whose folder was gone before the clean is left empty, and nothing counts as cleaned`() async throws {
        let fake = FakeApp()
        let folder = fake.write(64, to: ".npm/_cacache")
        let app = await fake.scannedApp()
        app.marks.setMarked(.npmCache, true)
        try FileManager.default.removeItem(atPath: folder)

        await app.cleaning.requestClean([.npmCache])
        await Condition { app.scan.rows[.npmCache]?.kilobytes == 0 && !app.scan.isCleaning }.met()
        #expect(app.scan.rows[.npmCache]?.state == .measured)
        #expect(app.scan.rows[.npmCache]?.result?.isEmpty == true)
        #expect(app.scan.rows[.npmCache]?.result?.paths == [])
        #expect(!app.marks.marked.contains(.npmCache))
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test
    func `scanning again after a clean starts from what was left, not from what was cleaned`() async throws {
        let fake = FakeApp()
        fake.writeFourItems()
        let app = await fake.scannedApp()
        let before = app.scan.tally.reclaimableKilobytes
        let cleaned = try #require(app.scan.rows[.npmCache]?.kilobytes)
        await app.cleaning.requestClean([.npmCache])
        await Condition { app.scan.rows[.npmCache]?.state == .cleaned && !app.scan.isCleaning }.met()

        app.scan.scan()
        #expect(app.scan.rows[.npmCache]?.shownKilobytes == 0)
        #expect(app.scan.rows.values.reduce(0) { $0 + $1.shownKilobytes } == before - cleaned)
        app.scan.stopScan()
        await Condition { !app.scan.isScanTaskRunning }.met()
    }

    @Test
    func `Pengki Dev on the account's own home cleans to the Trash, though deleting was saved`() async {
        let fake = FakeApp()
        fake.storage.set(false, forKey: Preferences.Key.moveToTrash)
        let cache = fake.write(64, to: ".npm/_cacache")
        let app = await fake.scannedApp(isAccountHome: true)
        await app.cleaning.requestClean([.npmCache])
        await Condition { app.scan.rows[.npmCache]?.state == .cleaned }.met()
        #expect(!FileManager.default.fileExists(atPath: cache))

        await app.cleaning.putBack(.npmCache)
        #expect(FileManager.default.fileExists(atPath: "\(cache)/blob"))
        #expect(!app.preferences.moveToTrash, "the saved choice is left as it was")
    }

    @Test
    func `while deleting, the row counts down what is left and Scan Again waits`() async throws {
        let fake = FakeApp()
        fake.write(64, to: ".npm/_cacache")
        let files = HeldDelete()
        defer { files.letGo() }
        let app = await fake.scannedApp(files: files)
        #expect(app.scan.canScanOrStop)
        let kilobytes = try #require(app.scan.rows[.npmCache]?.kilobytes)

        app.cleaning.moveToTrash = false
        await app.cleaning.requestClean([.npmCache])
        await Condition { app.cleaning.pendingClean != nil }.met()
        let pending = try #require(app.cleaning.pendingClean)
        let cleaning = Task {
            await app.cleaning.confirmClean(pending)
        }
        await Condition { app.scan.removedBytes(of: .npmCache) > 0 }.met()

        #expect(app.scan.isCleaning)
        #expect(!app.scan.canScanOrStop)
        app.scan.scan()
        #expect(!app.scan.isScanning, "a scan waits for the clean")
        let row = try #require(app.scan.rows[.npmCache])
        let removed = app.scan.removedBytes(of: .npmCache)
        #expect(row.leftKilobytes(removedBytes: removed) == kilobytes - 32)
        #expect(row.cleaningProgress(removedBytes: removed) == Double(32) / Double(kilobytes))

        files.letGo()
        await cleaning.value
        #expect(app.scan.canScanOrStop)
        #expect(app.scan.rows[.npmCache]?.state == .cleaned)
        #expect(app.scan.removedBytes(of: .npmCache) == 0)
    }
}

@MainActor
@Suite("Cleaning parts of DerivedData, end to end")
struct PartsCleaningFlowTests {
    /// An app that has scanned a DerivedData folder with the compilation
    /// cache and two projects, moving things to a Trash folder in the temp home.
    private func scanned(_ fake: FakeApp, apps: FakeDeveloperApps = FakeDeveloperApps()) async -> AppCoordinator {
        let derivedData = "Library/Developer/Xcode/DerivedData"
        fake.write(64, to: "\(derivedData)/CompilationCache.noindex")
        for project in ["Atlas", "Fieldwork"] {
            let folder = fake.write(32, to: "\(derivedData)/\(project)-abc")
            FileManager.default.createFile(
                atPath: "\(folder)/info.plist",
                contents: Data("""
                <?xml version="1.0" encoding="UTF-8"?>
                <plist version="1.0"><dict><key>WorkspacePath</key>\
                <string>\(fake.home.path)/Workspace/\(project)/\(project).xcodeproj</string></dict></plist>
                """.utf8),
            )
        }
        return await fake.scannedApp(apps: apps)
    }

    private func project(_ name: String, in app: AppCoordinator) throws -> String {
        try #require(app.scan.rows[.derivedData]?.result?.derivedData?.projects.first {
            $0.folder.hasSuffix("/\(name)-abc")
        }).folder
    }

    @Test
    func `ticking a project cleans just it, says so, and Put Back brings it back`() async throws {
        let fake = FakeApp()
        let app = await scanned(fake)
        let atlas = try project("Atlas", in: app)
        let before = try #require(app.scan.rows[.derivedData]?.result)
        let atlasKilobytes = before.kilobytes(of: .folder(atlas))
        #expect(app.cleaning.moveToTrash)

        app.marks.setMarked(.folder(atlas), of: .derivedData, true)
        #expect(app.scan.kilobytes(of: app.marks.markedParts(of: .derivedData), in: .derivedData) == atlasKilobytes)
        await app.cleaning.requestCleanParts(of: .derivedData)
        await Condition { app.cleaning.lastPartsClean(of: .derivedData) != nil }.met()

        let partsClean = try #require(app.cleaning.lastPartsClean(of: .derivedData))
        #expect(partsClean.summary == "1 project")
        #expect(partsClean.canPutBack)
        #expect(!FileManager.default.fileExists(atPath: atlas))
        #expect(try FileManager.default.fileExists(atPath: self.project("Fieldwork", in: app)))
        let left = try #require(app.scan.rows[.derivedData]?.result)
        #expect(left.kilobytes == before.kilobytes - atlasKilobytes)
        #expect(left.derivedData?.projects.count == 1)
        #expect(app.scan.rows[.derivedData]?.state == .measured)
        #expect(app.marks.markedParts(of: .derivedData).isEmpty)
        #expect(app.cleaning.trashedThisSession == atlasKilobytes)

        await app.cleaning.putBackParts(of: .derivedData)
        #expect(FileManager.default.fileExists(atPath: atlas))
        #expect(app.scan.rows[.derivedData]?.result == before)
        #expect(app.cleaning.lastPartsClean(of: .derivedData) == nil)
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test
    func `the shared cache asks to quit Xcode, and a project alone asks first while Xcode is open`() async throws {
        let fake = FakeApp()
        let app = await scanned(fake, apps: FakeDeveloperApps(running: [.xcode]))
        let atlas = try project("Atlas", in: app)

        app.marks.setMarked(.compilationCache, of: .derivedData, true)
        app.marks.setMarked(.folder(atlas), of: .derivedData, true)
        await app.cleaning.requestCleanParts(of: .derivedData)
        let quit = try #require(app.cleaning.pendingClean)
        guard case .quitApps([.xcode]) = quit.stage else {
            Issue.record("expected to be asked to quit Xcode")
            return
        }

        #expect(CleanPrompt.message(for: quit, moveToTrash: true).hasPrefix(
            "The compilation cache can't be cleaned while Xcode is open.",
        ))

        // Clean the Others: the project, once asked again with Xcode open.
        app.cleaning.cleanSkippingXcodeItems(quit)
        await Condition { app.cleaning.pendingClean != nil }.met()
        let confirm = try #require(app.cleaning.pendingClean)
        #expect(CleanPrompt.message(for: confirm, moveToTrash: true)
            == "DerivedData for Atlas goes to the Trash, so it can be put back. Xcode is open: if Atlas is open in "
            + "it, close it there first. Xcode builds it again either way.")
        #expect(FileManager.default.fileExists(atPath: atlas), "nothing goes before the answer")
    }
}

@MainActor
@Suite("Cleaning single build folders, end to end")
struct FolderCleaningFlowTests {
    @Test
    func `ticking a .build folder cleans just it, and Put Back brings it back`() async throws {
        let fake = FakeApp()
        let projects = "\(fake.home.path)/Workspace"
        for (name, kilobytes) in [("Atlas", 256), ("Fieldwork", 64)] {
            fake.write(kilobytes, to: "Workspace/\(name)/.build/debug")
            FileManager.default.createFile(atPath: "\(projects)/\(name)/Package.swift", contents: Data())
        }
        let app = await fake.scannedApp(projectFolders: projects)
        let before = try #require(app.scan.rows[.swiftpmBuilds]?.result)
        #expect(PartsListView.listsFolders(before))
        let atlas = try #require(before.paths.first { $0.hasSuffix("/Atlas/.build") })
        #expect(PartsListView.folderNames(before.paths)[atlas] == "Atlas")

        app.marks.setMarked(.folder(atlas), of: .swiftpmBuilds, true)
        #expect(CleanPrompt.partsSummary(app.marks.markedParts(of: .swiftpmBuilds), in: .swiftpmBuilds) == "1 folder")
        await app.cleaning.requestCleanParts(of: .swiftpmBuilds)
        await Condition { app.cleaning.lastPartsClean(of: .swiftpmBuilds) != nil }.met()

        #expect(!FileManager.default.fileExists(atPath: atlas))
        let left = try #require(app.scan.rows[.swiftpmBuilds]?.result)
        #expect(left.paths.count == 1)
        #expect(left.kilobytes == before.kilobytes - before.kilobytes(of: .folder(atlas)))

        await app.cleaning.putBackParts(of: .swiftpmBuilds)
        #expect(FileManager.default.fileExists(atPath: atlas))
        #expect(app.scan.rows[.swiftpmBuilds]?.result == before)
    }

    @Test
    func `a folder that couldn't be put back can be, once what took its place is gone`() async throws {
        let fake = FakeApp()
        let folders = ["CocoaPods", "ms-playwright"].map { fake.write(64, to: "Library/Caches/\($0)") }
        fake.write(32, to: "Library/Caches/JetBrains/Toolbox/backup")
        let app = await fake.scannedApp()
        let before = try #require(app.scan.rows[.toolCaches]?.result)
        // Nothing can leave Toolbox.
        let parent = "\(fake.home.path)/Library/Caches/JetBrains/Toolbox"
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: parent)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: parent) }
        await app.cleaning.requestClean([.toolCaches])
        await Condition { app.cleaning.lastPartsClean(of: .toolCaches) != nil && !app.scan.isCleaning }.met()
        let cleaned = app.cleaning.trashedThisSession

        fake.write(1, to: "Library/Caches/CocoaPods")
        await app.cleaning.putBackParts(of: .toolCaches)
        #expect(app.cleaning.cleanNotice?.title == "Some folders couldn't be put back")
        #expect(app.cleaning.lastPartsClean(of: .toolCaches)?.summary == "1 folder")
        #expect(app.cleaning.trashedThisSession == cleaned / 2)

        try FileManager.default.removeItem(atPath: folders[0])
        await app.cleaning.putBackParts(of: .toolCaches)
        #expect(folders.allSatisfy { FileManager.default.fileExists(atPath: $0) })
        #expect(app.scan.rows[.toolCaches]?.result == before)
        #expect(app.cleaning.lastPartsClean(of: .toolCaches) == nil)
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test(arguments: [true, false])
    func `ticked node_modules folders go, to the Trash when it's on, and the others stay`(
        moveToTrash: Bool,
    ) async throws {
        let fake = FakeApp()
        let projects = "\(fake.home.path)/Workspace"
        for (name, kilobytes) in [("web", 256), ("docs", 64), ("site", 32)] {
            fake.write(kilobytes, to: "Workspace/\(name)/node_modules/react")
            FileManager.default.createFile(atPath: "\(projects)/\(name)/package.json", contents: Data())
        }
        let app = await fake.scannedApp(projectFolders: projects)
        let before = try #require(app.scan.rows[.nodeModules]?.result)
        #expect(PartsListView.listsFolders(before))
        let folder = { (name: String) in try #require(before.paths.first { $0.hasSuffix("/\(name)/node_modules") }) }
        let web = try folder("web")
        let docs = try folder("docs")
        let site = try folder("site")
        #expect(PartsListView.folderNames(before.paths)[web] == "web")

        app.cleaning.moveToTrash = moveToTrash
        app.marks.setMarked(.folder(web), of: .nodeModules, true)
        app.marks.setMarked(.folder(docs), of: .nodeModules, true)
        await app.cleaning.requestCleanParts(of: .nodeModules)
        if !moveToTrash {
            await Condition { app.cleaning.pendingClean != nil }.met()
            let pending = try #require(app.cleaning.pendingClean, "deleting for good asks first")
            await app.cleaning.confirmClean(pending)
        }
        await Condition { app.cleaning.lastPartsClean(of: .nodeModules) != nil }.met()

        #expect(!FileManager.default.fileExists(atPath: web))
        #expect(!FileManager.default.fileExists(atPath: docs))
        #expect(FileManager.default.fileExists(atPath: "\(site)/react/blob"))
        let trashed = (try? FileManager.default.contentsOfDirectory(atPath: "\(fake.home.root)/Trash")) ?? []
        #expect(trashed.sorted() == (moveToTrash ? ["node_modules", "node_modules 2"] : []))
        let left = try #require(app.scan.rows[.nodeModules]?.result)
        #expect(left.paths == [site])
        #expect(left.label == "node_modules folders (1)")
    }
}
