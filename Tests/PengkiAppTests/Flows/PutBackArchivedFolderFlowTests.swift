import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Put Back of a build folder with an Xcode archive once a scan has replaced
/// the rows, with the real models on a fake home.
@MainActor
@Suite("Put Back a folder with an archive, end to end")
struct PutBackArchivedFolderFlowTests {
    private let fake = FakeApp()

    /// Ticks `folder`, asks to clean it, and gives the question.
    private func question(_ folder: String, in app: AppCoordinator) async throws -> PendingClean {
        app.marks.setMarked(.folder(folder), of: .xcodeBuilds, true)
        await app.cleaning.requestCleanParts(of: .xcodeBuilds)
        await Condition { app.cleaning.pendingClean != nil }.met()
        return try #require(app.cleaning.pendingClean)
    }

    @Test(arguments: [true, false])
    func `cleaned before a scan, it comes back after it, named above the list, and asks again`(
        moveToTrash: Bool,
    ) async throws {
        self.fake.write(16, to: "Workspace/Atlas/build/XCBuildData")
        let archive = self.fake.write(64, to: "Workspace/Atlas/build/App.xcarchive")
        FileManager.default.createFile(
            atPath: "\(self.fake.home.path)/Workspace/Atlas/Package.swift",
            contents: Data(),
        )
        let isThere = { FileManager.default.fileExists(atPath: "\(archive)/blob") }
        let app = await self.fake.scannedApp(projectFolders: "\(self.fake.home.path)/Workspace")
        let before = try #require(app.scan.rows[.xcodeBuilds]?.result)
        let folder = try #require(before.uncounted?.first)
        app.cleaning.moveToTrash = moveToTrash
        try await app.cleaning.confirmClean(self.question(folder.path, in: app))
        #expect(!isThere())
        await app.scan.scanAndWait()

        let size = SizeText.of(kilobytes: folder.kilobytes)
        #expect(app.overview.earlierCleansNote == "\(size) from earlier can be put back")
        #expect(app.overview.selectLastCleaned() == .xcodeBuilds)
        await app.overview.putBackLastClean(of: .xcodeBuilds)
        #expect(isThere())
        #expect(app.scan.rows[.xcodeBuilds]?.result == before, "it still doesn't count")
        #expect(app.cleaning.trashedThisSession == 0)
        #expect(app.overview.earlierCleansNote == nil)

        let words = try await CleanQuestion(self.question(folder.path, in: app), moveToTrash: moveToTrash)
        #expect(words.cautions.contains { $0.contains("an Xcode archive, App.xcarchive") })
        #expect(isThere(), "nothing goes before the answer")
    }

    @Test
    func `cleaned with others that are deleted, it has a line of its own in the record`() async throws {
        self.fake.write(64, to: "Workspace/Atlas/build/App.xcarchive")
        self.fake.write(256, to: "Workspace/Kite/build/XCBuildData")
        self.fake.write(16, to: "Workspace/Atlas/build/XCBuildData")
        for project in ["Atlas", "Kite"] {
            let manifest = "\(self.fake.home.path)/Workspace/\(project)/Package.swift"
            FileManager.default.createFile(atPath: manifest, contents: Data())
        }
        let app = await self.fake.scannedApp(projectFolders: "\(self.fake.home.path)/Workspace")
        let before = try #require(app.scan.rows[.xcodeBuilds]?.result)
        let archived = try #require(before.uncounted?.first)
        app.cleaning.moveToTrash = false
        try app.marks.setMarked(.folder(#require(before.paths.first)), of: .xcodeBuilds, true)
        try await app.cleaning.confirmClean(self.question(archived.path, in: app))
        await app.scan.scanAndWait()
        await app.overview.putBackLastClean(of: .xcodeBuilds)

        await Condition { self.fake.record.lines.count == 3 }.met()
        let lines = self.fake.record.lines.sorted { $0.date < $1.date }
        #expect(lines.map(\.change) == [before.kilobytes, archived.kilobytes, -archived.kilobytes])
        #expect(lines.map(\.to) == [.forGood, .trash, .trash])
        #expect(lines.map(\.counted) == [lines[0].date, lines[1].date, lines[1].date])
        #expect(FileManager.default.fileExists(atPath: archived.path))
    }
}
