import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Cleans that find folders something else removed since the scan, with the
/// real models on a fake home.
@MainActor
@Suite("Cleaning what was already gone, end to end")
struct AlreadyGoneFlowTests {
    private let fake = FakeApp()

    @Test
    func `one message names each item that was already gone, and nothing counts as cleaned`() async throws {
        let npm = self.fake.write(64, to: ".npm/_cacache")
        let pods = self.fake.write(32, to: "Library/Caches/CocoaPods")
        let app = await self.fake.scannedApp()
        try FileManager.default.removeItem(atPath: npm)
        try FileManager.default.removeItem(atPath: pods)

        await app.cleaning.requestClean([.npmCache, .toolCaches])
        await Condition { app.cleaning.cleanNotice != nil }.met()
        #expect(app.cleaning.cleanNotice?.title == "Some things were already gone")
        #expect(app.cleaning.cleanNotice?.message == """
        npm cache: already gone, so there was nothing to clean.

        Tool caches: already gone, so there was nothing to clean.
        """)
        #expect(app.scan.rows[.npmCache]?.result?.isEmpty == true)
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test
    func `an item with one folder already gone counts and puts back only the other`() async throws {
        let gone = self.fake.write(64, to: "Library/Caches/CocoaPods")
        let went = self.fake.write(32, to: "Library/Caches/ms-playwright")
        let app = await self.fake.scannedApp()
        let before = try #require(app.scan.rows[.toolCaches]?.result)
        let kilobytes = try before
            .kilobytes(of: .folder(#require(before.paths.first { $0.hasSuffix("/ms-playwright") })))
        try FileManager.default.removeItem(atPath: gone)

        await app.cleaning.requestClean([.toolCaches])
        await Condition { app.scan.rows[.toolCaches]?.state == .cleaned && !app.scan.isCleaning }.met()
        #expect(app.scan.rows[.toolCaches]?.kilobytes == kilobytes)
        #expect(app.cleaning.trashedThisSession == kilobytes)
        #expect(app.scan.rows[.toolCaches]?.share?.isWhole == true, "nothing stays, so the ring eats all of it")
        #expect(app.cleaning.cleanNotice == nil, "the rest was cleaned, so there's nothing to say")

        await app.cleaning.putBack(.toolCaches)
        #expect(FileManager.default.fileExists(atPath: went))
        #expect(app.scan.rows[.toolCaches]?.kilobytes == kilobytes)
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test
    func `ticked folders already gone leave the row and don't count, and are said when all were`() async throws {
        let projects = "\(self.fake.home.path)/Workspace"
        for (name, kilobytes) in [("web", 256), ("docs", 64), ("site", 32)] {
            self.fake.write(kilobytes, to: "Workspace/\(name)/node_modules/react")
            FileManager.default.createFile(atPath: "\(projects)/\(name)/package.json", contents: Data())
        }
        let app = await self.fake.scannedApp(projectFolders: projects)
        let before = try #require(app.scan.rows[.nodeModules]?.result)
        let part = { (name: String) in
            try ItemPart.folder(#require(before.paths.first { $0.hasSuffix("/\(name)/node_modules") }))
        }
        let (web, docs, site) = try (part("web"), part("docs"), part("site"))
        try FileManager.default.removeItem(atPath: "\(projects)/web/node_modules")

        app.marks.setMarked(web, of: .nodeModules, true)
        app.marks.setMarked(docs, of: .nodeModules, true)
        await app.cleaning.requestCleanParts(of: .nodeModules)
        await Condition { app.cleaning.lastPartsClean(of: .nodeModules) != nil }.met()
        #expect(app.cleaning.lastPartsClean(of: .nodeModules)?.parts == [docs])
        #expect(app.cleaning.trashedThisSession == before.kilobytes(of: docs))
        #expect(app.scan.rows[.nodeModules]?.result == before.removing([web, docs]))
        #expect(app.marks.markedParts(of: .nodeModules).isEmpty)
        #expect(app.cleaning.cleanNotice == nil)
        await app.cleaning.putBackParts(of: .nodeModules)
        #expect(app.scan.rows[.nodeModules]?.result == before.removing([web]))

        try FileManager.default.removeItem(atPath: "\(projects)/site/node_modules")
        app.marks.setMarked(site, of: .nodeModules, true)
        await app.cleaning.requestCleanParts(of: .nodeModules)
        await Condition { app.cleaning.cleanNotice != nil }.met()
        #expect(app.cleaning.cleanNotice?.message
            == "node_modules folders: 1 folder already gone, so there was nothing to clean.")
        #expect(app.scan.rows[.nodeModules]?.result == before.removing([web, site]))
        #expect(app.marks.markedParts(of: .nodeModules).isEmpty)
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test
    func `cleaning a whole item unticks its folders that were already gone, and not one that stayed`() async throws {
        let projects = "\(self.fake.home.path)/Workspace"
        for name in ["web", "docs", "site"] {
            self.fake.write(64, to: "Workspace/\(name)/node_modules/react")
            FileManager.default.createFile(atPath: "\(projects)/\(name)/package.json", contents: Data())
        }
        let app = await self.fake.scannedApp(projectFolders: projects)
        let before = try #require(app.scan.rows[.nodeModules]?.result)
        let part = { (name: String) in
            try ItemPart.folder(#require(before.paths.first { $0.hasSuffix("/\(name)/node_modules") }))
        }
        let (web, site) = try (part("web"), part("site"))
        app.marks.setMarked(web, of: .nodeModules, true)
        app.marks.setMarked(site, of: .nodeModules, true)
        try FileManager.default.removeItem(atPath: "\(projects)/web/node_modules")
        // Nothing can leave site.
        let locked = "\(projects)/site"
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: locked)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked) }

        await app.cleaning.requestClean([.nodeModules])
        await Condition { app.cleaning.cleanNotice != nil }.met()
        #expect(try app.scan.rows[.nodeModules]?.result == before.removing([web, part("docs")]))
        #expect(app.marks.markedParts(of: .nodeModules) == [site])
    }

    @Test
    func `nothing stays ticked in an item that was all gone`() async throws {
        let project = self.fake.write(64, to: "Library/Developer/Xcode/DerivedData/Atlas-abc")
        let app = await self.fake.scannedApp()
        app.marks.setMarked(.other, of: .derivedData, true)
        try FileManager.default.removeItem(atPath: URL(fileURLWithPath: project).deletingLastPathComponent().path)

        await app.cleaning.requestClean([.derivedData])
        await Condition { app.cleaning.cleanNotice != nil }.met()
        #expect(app.scan.rows[.derivedData]?.kilobytes == 0)
        #expect(app.marks.markedParts(of: .derivedData).isEmpty)
    }
}
