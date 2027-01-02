import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Quitting as soon as a clean or a Put Back has ended, with the whole app.
@MainActor
@Suite("Quitting after a clean")
struct QuitAfterCleanFlowTests {
    private let fake = FakeApp()

    /// Quits while the record doesn't answer, and then lets it.
    private func quit(_ app: AppCoordinator) async {
        #expect(app.quit.requested(bySystem: false) == .later)
        #expect(self.fake.activator.resumedQuits == 0)
        self.fake.record.answer = .keeps
        await app.quit.held?.value
        #expect(self.fake.activator.resumedQuits == 1)
    }

    @Test
    func `the app goes only once what the clean took is written down`() async {
        self.fake.write(16, to: ".npm/_cacache")
        self.fake.record.answer = .never
        let app = await self.fake.scannedApp()
        await app.cleaning.requestClean([.npmCache])
        await Condition { app.scan.cleansBegun == 1 && !app.scan.isCleaning }.met()

        await self.quit(app)
        #expect(self.fake.record.lines.map(\.item) == [.npmCache])
    }

    @Test(arguments: [false, true])
    func `a clean from the menu bar panel is waited for too, and so is its Put Back`(putsBack: Bool) async {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        if !putsBack {
            self.fake.record.answer = .never
        }
        await app.menuBar.clean()
        if putsBack {
            await Condition { !app.scan.isWritingRecord }.met()
            self.fake.record.answer = .never
            await app.menuBar.putBack()
        }

        await self.quit(app)
        #expect(self.fake.record.lines.count == (putsBack ? 6 : 3))
    }

    /// One that just changed in a worktree, and one with an Xcode archive.
    @Test(arguments: [Item.swiftpmBuilds, .xcodeBuilds])
    func `a clean of a folder that doesn't count is waited for too`(item: Item) async throws {
        let app = try await self.fake.appWithAWorktree(projectFolders: "Workspace/Atlas")
        self.fake.write(64, to: "Workspace/fix-login/.build")
        self.fake.write(64, to: "Workspace/Atlas/build/XCBuildData")
        self.fake.write(64, to: "Workspace/Atlas/build/App.xcarchive")
        for project in ["fix-login", "Atlas"] {
            let manifest = "\(self.fake.home.path)/Workspace/\(project)/Package.swift"
            FileManager.default.createFile(atPath: manifest, contents: Data())
        }
        await app.scan.scanAndWait()
        let folder = try #require(app.scan.rows[item]?.result?.uncounted?.first)
        app.marks.setMarked(.folder(folder.path), of: item, true)
        await app.cleaning.requestCleanParts(of: item)
        await Condition { app.cleaning.pendingClean != nil }.met()
        self.fake.record.answer = .never
        try await app.cleaning.confirmClean(#require(app.cleaning.pendingClean))

        await self.quit(app)
        #expect(self.fake.record.lines.map(\.change) == [folder.kilobytes])
        #expect(!FileManager.default.fileExists(atPath: folder.path))
    }

    @Test(arguments: [false, true])
    func `a big thing that went to the Trash is waited for too, and so is its Put Back`(putsBack: Bool) async throws {
        self.fake.write(300, to: "Work/Trip")
        let app = await self.fake.scannedApp()
        let home = try #require(app.scan.policy?.homeReal)
        let trip = FoundThing(thing: LargeThing(path: "\(home)/Work/Trip", kind: .folder, kilobytes: 300))
        app.largeThings.look(besides: [])
        await Condition { app.largeThings.look == .ended }.met()
        let told = try #require(await app.largeThings.check(trip))
        if !putsBack {
            self.fake.record.answer = .never
        }
        _ = await app.largeThings.moveToTrash(trip, told: told)
        if putsBack {
            await Condition { !app.scan.isWritingRecord }.met()
            self.fake.record.answer = .never
            _ = await app.largeThings.putBack(trip)
        }

        await self.quit(app)
        #expect(self.fake.record.lines.map(\.change) == (putsBack ? [300, -300] : [300]))
        #expect(FileManager.default.fileExists(atPath: trip.id) == putsBack)
    }
}
