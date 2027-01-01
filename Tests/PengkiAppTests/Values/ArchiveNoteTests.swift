import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Archive note")
struct ArchiveNoteTests {
    private let builds = ArchivedBuilds()

    private func note(_ paths: [String], archives: [String] = ["App.xcarchive"]) -> ArchiveNote? {
        ArchiveNote(paths.map { .folder($0) }, of: self.builds.result(archives: archives))
    }

    @Test
    func `its folder has a line of its own, which says that no build brings back what's inside`() throws {
        let note = try #require(self.note([self.builds.kite, self.builds.atlas]))
        #expect(note.line
            == CleanQuestionLine(kind: .archived, names: "Atlas/build", size: SizeText.of(kilobytes: 1024)))
        #expect(note.line.kind.after == "Building doesn't bring back what's archived inside")
        #expect(note.line.kind.isCaution)
        #expect(!note.isAll)
        #expect(self.note([self.builds.atlas])?.isAll == true)
        #expect(self.note([self.builds.kite]) == nil)
    }

    @Test
    func `it names the archive and the day it was made; of many, the first ones and how many more`() {
        #expect(self.note([self.builds.atlas])?.caution
            == "Atlas/build holds an Xcode archive, App.xcarchive from 2026-10-19.")
        #expect(self.note([self.builds.atlas], archives: ["1", "2", "3", "4", "5"])?.caution
            == "Atlas/build holds 5 Xcode archives, "
            + "1 from 2026-10-19, 2 from 2026-10-19, 3 from 2026-10-19 and 2 more.")
    }

    @Test(arguments: [true, false])
    func `on its own it goes to the Trash whatever the toggle, so Clean is the main button`(moveToTrash: Bool) {
        func action(_ paths: [String]) -> QuestionAction {
            let pending = CleanPrompt.partsQuestion(
                Set(paths.map { .folder($0) }),
                of: .xcodeBuilds,
                in: self.builds.result(),
                xcodeOpen: false,
                stage: .confirm,
            )
            return CleanQuestion(pending, moveToTrash: moveToTrash).action
        }
        #expect(action([self.builds.atlas]).outcome == .canComeBack)
        #expect(action([self.builds.atlas, self.builds.kite]).outcome == (moveToTrash ? .canComeBack : .goneForGood))
    }

    @Test
    func `while Xcode is open, it doesn't say that Xcode builds the archive again`() {
        func cautions(_ paths: [String]) -> [String] {
            let pending = CleanPrompt.partsQuestion(
                Set(paths.map { .folder($0) }),
                of: .xcodeBuilds,
                in: self.builds.result(),
                xcodeOpen: true,
                stage: .confirm,
            )
            return CleanQuestion(pending, moveToTrash: true).cautions
        }
        #expect(cautions([self.builds.atlas]).last
            == "Xcode is open: if Atlas is open in it, close it there first.")
        #expect(cautions([self.builds.kite])
            == ["Xcode is open: if Kite is open in it, close it there first. Xcode builds it again either way."])
    }
}
