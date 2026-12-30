import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Put Back once a scan has replaced the rows, beside a build folder that just
/// changed in a git worktree, with the real models and git on a fake home.
@MainActor
@Suite("Put Back a folder that just changed, end to end")
struct PutBackRecentFolderFlowTests {
    private let fake = FakeApp()

    /// A package's build folder in a project, which counts, and one in the
    /// worktree `fix-login`, which doesn't yet.
    private func scanned() async throws -> (AppCoordinator, settled: String, recent: String) {
        let projects = "\(self.fake.home.path)/Workspace"
        let worktree = ".agent/worktrees/fix-login"
        FileManager.default.makeFolder("\(projects)/Atlas")
        let runner = LiveProcessRunner(environment: self.fake.environment())
        let identity = ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false"]
        for arguments in [
            ["init", "-q", "-b", "main"],
            ["commit", "-q", "--allow-empty", "-m", "First"],
            ["worktree", "add", "-q", "-b", "fix-login", "\(self.fake.home.path)/\(worktree)"],
        ] {
            let output = await runner.run("git", ["-C", "\(projects)/Atlas"] + identity + arguments)
            try #require(output?.succeeded == true)
        }
        for (project, kilobytes) in [("Workspace/Kite", 256), (worktree, 64)] {
            self.fake.write(kilobytes, to: "\(project)/.build")
            FileManager.default.createFile(atPath: "\(self.fake.home.path)/\(project)/Package.swift", contents: Data())
        }

        let app = await self.fake.scannedApp(projectFolders: projects, git: LiveGitClient(runner: runner))
        let result = try #require(app.scan.rows[.swiftpmBuilds]?.result)
        return try (app, #require(result.paths.first), #require(result.worktrees?.keys.first))
    }

    private func exist(_ folders: String...) -> [Bool] {
        folders.map { FileManager.default.fileExists(atPath: "\($0)/blob") }
    }

    /// Ticks `folder`, asks to clean it, and gives the question.
    private func question(_ folder: String, in app: AppCoordinator) async throws -> PendingClean {
        app.marks.setMarked(.folder(folder), of: .swiftpmBuilds, true)
        await app.cleaning.requestCleanParts(of: .swiftpmBuilds)
        await Condition { app.cleaning.pendingClean != nil }.met()
        return try #require(app.cleaning.pendingClean)
    }

    @Test
    func `cleaned before a scan, it comes back after it, named above the list, and asks again`() async throws {
        let (app, _, recent) = try await self.scanned()
        let row = try #require(app.scan.rows[.swiftpmBuilds])
        let size = SizeText.of(kilobytes: row.uncountedKilobytes)
        try await app.cleaning.confirmClean(self.question(recent, in: app))
        #expect(self.exist(recent) == [false])
        await app.scan.scanAndWait()

        #expect(app.overview.earlierCleansNote == "\(size) from earlier can be put back")
        #expect(app.overview.selectLastCleaned() == .swiftpmBuilds)
        let clean = try #require(app.cleaning.earlierCleans(of: .swiftpmBuilds).first)
        #expect(clean.sentence == "Moved 1 folder to the Trash earlier, \(size).")
        await app.cleaning.putBack(clean, of: .swiftpmBuilds)
        #expect(self.exist(recent) == [true])
        #expect(app.scan.rows[.swiftpmBuilds]?.result == row.result, "it still doesn't count")
        #expect(app.cleaning.trashedThisSession == 0)
        #expect(app.overview.earlierCleansNote == nil)
        await Condition { self.fake.record.lines.count == 2 }.met()
        let lines = self.fake.record.lines
        #expect(lines.map(\.change) == [row.uncountedKilobytes, -row.uncountedKilobytes])
        #expect(lines.map(\.counted) == [lines.first?.date, lines.first?.date])

        #expect(try await !self.question(recent, in: app).recentNote.isEmpty)
        #expect(self.exist(recent) == [true], "nothing goes before the answer")
    }

    @Test
    func `a row with only that left says so, and offers to put back what was cleaned beside it`() async throws {
        let (app, settled, recent) = try await self.scanned()
        let before = app.scan.rows[.swiftpmBuilds]?.result
        await app.cleaning.requestClean([.swiftpmBuilds])
        await Condition { app.cleaning.trashedThisSession > 0 && !app.scan.isCleaning }.met()
        await app.scan.scanAndWait()
        #expect(self.exist(settled, recent) == [false, true])

        let tree = AccessibilityTree(OverviewContentView().environment(models: app), width: 900, height: 1100)
        let label = try SpokenRow(#require(app.scan.rows[.swiftpmBuilds]), marked: false, warning: nil).label
        let row = try #require(tree.all.first { $0.label == label })
        #expect(row.value.contains("not counted yet, some to put back"))
        try #require(row.actions == ["Put Back"])
        row.perform("Put Back")
        await Condition { app.scan.rows[.swiftpmBuilds]?.isLive == true && !app.scan.isCleaning }.met()
        #expect(self.exist(settled, recent) == [true, true])
        #expect(app.scan.rows[.swiftpmBuilds]?.result == before)
    }
}
