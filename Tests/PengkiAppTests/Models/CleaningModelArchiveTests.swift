import PengkiKit
import Testing
@testable import PengkiApp

/// Cleaning a build folder with an Xcode archive: only ticked, after a
/// question that names it, and always to the Trash.
@MainActor
@Suite("Cleaning folders with an archive")
struct CleaningModelArchiveTests {
    private let builds = ArchivedBuilds()
    private let marks = FakeMarking()

    /// Asks to clean `folders`, and gives the question.
    private func question(_ folders: [String], _ cleaning: CleaningModel) async throws -> PendingClean {
        self.marks.parts[.xcodeBuilds] = Set(folders.map { .folder($0) })
        await cleaning.requestCleanParts(of: .xcodeBuilds)
        await Condition { cleaning.pendingClean != nil }.met()
        return try #require(cleaning.pendingClean)
    }

    private func cleaning(_ rows: FakeScanRows, moveToTrash: Bool) -> CleaningModel {
        CleaningModel(scan: rows, marks: self.marks, apps: FakeRunningApps(), moveToTrash: moveToTrash)
    }

    @Test(arguments: [true, false])
    func `ticked, it asks first and goes to the Trash, whatever Move to Trash says`(moveToTrash: Bool) async throws {
        let rows = FakeScanRows([self.builds.result()])
        let cleaning = self.cleaning(rows, moveToTrash: moveToTrash)

        let question = try await self.question([self.builds.atlas], cleaning)
        #expect(rows.cleansBegun == 0, "nothing goes before the answer")
        let words = CleanQuestion(question, moveToTrash: moveToTrash)
        #expect(!words.deletes)
        #expect(!words.takesForGood)
        #expect(words.title == "Clean \(SizeText.of(kilobytes: 1024))?")
        #expect(words.destination == "It goes to the Trash, so you can put it back.")
        #expect(words.lines == [
            CleanQuestionLine(kind: .archived, names: "Atlas/build", size: SizeText.of(kilobytes: 1024)),
        ])
        #expect(words.cautions == ["Atlas/build holds an Xcode archive, App.xcarchive from 2026-10-19."])

        await cleaning.confirmClean(question)
        #expect(cleaning.trashedThisSession == 1024)
        #expect(rows.rows[.xcodeBuilds]?.kilobytes == 3072, "it never counted")
        await cleaning.putBackParts(of: .xcodeBuilds)
        #expect(rows.rows[.xcodeBuilds]?.result == self.builds.result())
    }

    @Test
    func `the others are deleted beside it, and it can still be put back`() async throws {
        let rows = FakeScanRows([self.builds.result()])
        let cleaning = self.cleaning(rows, moveToTrash: false)

        let question = try await self.question([self.builds.kite, self.builds.atlas], cleaning)
        let words = CleanQuestion(question, moveToTrash: false)
        #expect(words.deletes)
        #expect(words.title == "Delete \(SizeText.of(kilobytes: 3072)) for good, and move Atlas/build to the Trash?")
        #expect(words.destination == "Atlas/build can be put back. The rest can't.")
        #expect(words.lines == [
            CleanQuestionLine(kind: .rebuild, names: "Kite/build", size: SizeText.of(kilobytes: 3072)),
            CleanQuestionLine(kind: .archived, names: "Atlas/build", size: SizeText.of(kilobytes: 1024)),
        ])

        await cleaning.confirmClean(question)
        #expect(cleaning.deletedThisSession == 3072)
        #expect(cleaning.trashedThisSession == 1024)
        await cleaning.putBackParts(of: .xcodeBuilds)
        #expect(rows.rows[.xcodeBuilds]?.result == self.builds.result(kite: 0))
    }
}
