import PengkiKit
import Testing
@testable import PengkiApp

/// Cleaning folders in which a build may be running: only one ticked by
/// itself goes, after a question, and no size counts it.
@MainActor
@Suite("Cleaning folders that just changed")
struct CleaningModelRecentTests {
    private let builds = RecentBuilds()
    private let marks = FakeMarking()

    private func rows(settled: Int64 = 3072, repository: String? = nil) -> FakeScanRows {
        let rows = FakeScanRows([self.builds.result(settled: settled, repository: repository)])
        rows.now = self.builds.now
        return rows
    }

    private func cleaning(_ rows: FakeScanRows, moveToTrash: Bool = true) -> CleaningModel {
        CleaningModel(scan: rows, marks: self.marks, apps: FakeRunningApps(), moveToTrash: moveToTrash)
    }

    /// Asks to clean what is ticked, and gives the question.
    private func question(_ cleaning: CleaningModel) async throws -> PendingClean {
        await cleaning.requestCleanParts(of: .swiftpmBuilds)
        await Condition { cleaning.pendingClean != nil }.met()
        return try #require(cleaning.pendingClean)
    }

    @Test(arguments: [0, 3072] as [Int64])
    func `ticked, one asks first, even to the Trash, and no size counts it`(settled: Int64) async throws {
        let rows = self.rows(settled: settled)
        let cleaning = self.cleaning(rows)
        self.marks.parts[.swiftpmBuilds] = [.folder(self.builds.recent)]

        let question = try await self.question(cleaning)
        #expect(rows.cleansBegun == 0, "nothing goes before the answer")
        let words = CleanQuestion(question, moveToTrash: true)
        #expect(words.title == "Clean \(SizeText.of(kilobytes: 1024))?")
        #expect(words.lines.map(\.names) == ["fix-login/.build"])
        #expect(words.cautions == ["It changed \(self.builds.ago), so something may be building in it."])

        await cleaning.confirmClean(question)
        #expect(rows.started.map(\.kilobytes) == [0])
        #expect(rows.took[.swiftpmBuilds] == 0)
        #expect(rows.rows[.swiftpmBuilds]?.result?.uncounted == [])
        #expect(rows.rows[.swiftpmBuilds]?.kilobytes == settled)
        #expect(cleaning.trashedThisSession == 1024)

        await cleaning.putBackParts(of: .swiftpmBuilds)
        #expect(rows.rows[.swiftpmBuilds]?.result == self.builds.result(settled: settled))
        #expect(cleaning.trashedThisSession == 0)
    }

    @Test
    func `with one that counts, the row loses only what counted`() async throws {
        let rows = self.rows()
        let cleaning = self.cleaning(rows, moveToTrash: false)
        self.marks.parts[.swiftpmBuilds] = [.folder(self.builds.recent), .folder(self.builds.settled)]

        let question = try await self.question(cleaning)
        #expect(question.kilobytes == 4096)
        await cleaning.confirmClean(question)
        #expect(rows.started.map(\.kilobytes) == [3072])
        #expect(rows.started.map(\.uncounted) == [1024])
        #expect(rows.took[.swiftpmBuilds] == 3072)
        #expect(rows.rows[.swiftpmBuilds]?.kilobytes == 0)
        #expect(cleaning.deletedThisSession == 4096)
    }

    @Test
    func `a program at work in it as the question is asked is named, and one elsewhere isn't`() async throws {
        let rows = self.rows()
        rows.programs = [self.builds.recent: "swift-package", self.builds.settled: "cargo"]
        let cleaning = self.cleaning(rows)
        self.marks.parts[.swiftpmBuilds] = [.folder(self.builds.recent), .folder(self.builds.settled)]
        let question = try await self.question(cleaning)
        #expect(question.recentNote.contains("swift-package is using it now"))
        #expect(!question.recentNote.contains("cargo"))
    }

    @Test
    func `the question names its git repository too`() async throws {
        let cleaning = self.cleaning(self.rows(repository: "\(self.builds.recent)/Tool"))
        self.marks.parts[.swiftpmBuilds] = [.folder(self.builds.recent)]
        let question = try await self.question(cleaning)
        #expect(!question.recentNote.isEmpty)
        #expect(question.keptNote == "fix-login/.build holds a git repository, Tool: its edits and commits go too.")
    }

    @Test
    func `cleaning the item leaves it on the row, to clean next, and both can be put back`() async throws {
        let rows = self.rows()
        let cleaning = self.cleaning(rows)
        #expect(!cleaning.needsConfirmation([.swiftpmBuilds]))
        await cleaning.requestClean([.swiftpmBuilds])
        await Condition { cleaning.trashedThisSession == 3072 && !rows.isCleaning }.met()
        let left = try #require(rows.rows[.swiftpmBuilds])
        #expect(left.result?.uncounted == self.builds.result().uncounted)
        #expect(left.kilobytes == 0)
        #expect(left.hasPartsToClean)
        #expect(cleaning.toldPartsClean(of: .swiftpmBuilds)?.canPutBack == true)

        self.marks.parts[.swiftpmBuilds] = [.folder(self.builds.recent)]
        try await cleaning.confirmClean(self.question(cleaning))
        #expect(cleaning.trashedThisSession == 4096)
        await cleaning.putBackParts(of: .swiftpmBuilds)
        #expect(rows.rows[.swiftpmBuilds]?.result == self.builds.result())
        #expect(cleaning.trashedThisSession == 0)
    }

    @Test
    func `with only that there is nothing to clean`() async {
        let rows = self.rows(settled: 0)
        let cleaning = self.cleaning(rows)
        await cleaning.requestClean([.swiftpmBuilds])
        await Condition { cleaning.canAsk }.met()
        #expect(rows.cleansBegun == 0)
    }

    @Test
    func `a scan that starts while the programs are looked up leaves nothing to ask, and a notice says so`() async {
        let rows = self.rows()
        rows.onPrograms = { rows.startScan() }
        let cleaning = self.cleaning(rows)
        self.marks.parts[.swiftpmBuilds] = [.folder(self.builds.recent)]
        await cleaning.requestCleanParts(of: .swiftpmBuilds)
        await Condition { cleaning.pendingClean != nil || cleaning.cleanNotice != nil }.met()
        #expect(cleaning.pendingClean == nil)
        #expect(cleaning.cleanNotice == .rowsTaken)
    }
}
