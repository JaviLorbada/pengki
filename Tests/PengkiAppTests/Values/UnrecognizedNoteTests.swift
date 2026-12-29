import Testing
@testable import PengkiApp
@testable import PengkiKit

@Suite("The question about folders Xcode didn't make")
struct UnrecognizedNoteTests {
    private func folder(
        _ name: String,
        _ repository: RepositoryFinding = .notFound,
        isGone: Bool = false,
    ) -> CheckedFolder {
        CheckedFolder(
            folder: UnrecognizedFolder(path: "/w/\(name)", isRepository: false),
            check: FolderCheck(repository: repository, id: nil, isGone: isGone),
        )
    }

    private func pending(_ folders: [CheckedFolder], parts: Set<ItemPart> = []) -> PendingClean {
        PendingClean(
            items: [.derivedData],
            stage: .confirm,
            kilobytes: parts.isEmpty ? 0 : 2_000_000,
            parts: parts,
            folders: folders,
            partsSubject: "DerivedData for Atlas",
        )
    }

    @Test
    func `one folder is named, goes to the Trash and doesn't come back by building`() {
        let pending = self.pending([self.folder("Notes")])
        for moveToTrash in [true, false] {
            #expect(CleanPrompt.title(for: pending, moveToTrash: moveToTrash) == "Move Notes to the Trash?")
            let question = CleanQuestion(pending, moveToTrash: moveToTrash)
            #expect(question.destination == "It goes to the Trash, so you can put it back.")
            #expect(question.lines == [CleanQuestionLine(kind: .unrecognized, names: "Notes", size: nil)])
            #expect(question.cautions.isEmpty)
            #expect(!pending.deletes(moveToTrash: moveToTrash))
        }
    }

    @Test
    func `it says which were gone, beside those that go or stay`() {
        let old = self.folder("Old", .unknown, isGone: true)
        let note = UnrecognizedNote(folders: [old, self.folder("Notes")])
        #expect(note.subject == "Notes")
        #expect(note.line?.names == "Notes")
        #expect(note.cautions == ["Old is already gone."])
        let two = UnrecognizedNote(folders: [old, self.folder("Drafts", .unknown, isGone: true)])
        #expect(two.subject == nil)
        #expect(two.line == nil)
        #expect(two.cautions == ["Old and Drafts are already gone."])
    }

    @Test
    func `it says which are git repositories, which hold one, and which stays`() {
        let note = UnrecognizedNote(folders: [
            self.folder("Atlas", .found(itself: true, inside: [])),
            self.folder("Locked", .unknown),
            self.folder("Notes"),
            self.folder("Work", .found(itself: false, inside: ["client/api"])),
        ])
        #expect(note.subject == "3 folders")
        #expect(note.line?.names == "Atlas, Notes and Work")
        #expect(note.cautions == [
            "Atlas is a git repository. Work holds a git repository, client/api. Their edits and commits go too.",
            "Locked stays, since Pengki can't read all of it.",
        ])
    }

    @Test
    func `it names every repository a folder holds, or counts those past eight`() {
        let inside = (1...8).map { "r\($0)" }
        let named = UnrecognizedNote(folders: [
            self.folder("Fork", .found(itself: true, inside: ["vendor"])),
            self.folder("Work", .found(itself: false, inside: Array(inside.prefix(7)))),
        ])
        #expect(named.cautions == [
            "Fork is a git repository. Fork also holds a git "
                + "repository, vendor. Work holds 7 git repositories, r1, r2, r3, r4, r5, r6 and r7. Their edits "
                + "and commits go too.",
        ])

        let counted = UnrecognizedNote(folders: [
            self.folder("Fork", .found(itself: true, inside: ["vendor"])),
            self.folder("Work", .found(itself: false, inside: inside)),
        ])
        #expect(counted.cautions == [
            "Fork is a git repository. Fork and Work hold 9 git "
                + "repositories. Their edits and commits go too.",
        ])
    }

    @Test
    func `with parts deleted for good, it says the folders still go to the Trash`() {
        let pending = self.pending([self.folder("Notes")], parts: [.folder("/w/Atlas-abc")])
        let size = SizeText.of(kilobytes: 2_000_000)
        #expect(CleanPrompt.title(for: pending, moveToTrash: true) == "Clean \(size) and Notes?")
        #expect(CleanPrompt.title(for: pending, moveToTrash: false)
            == "Delete \(size) for good, and move Notes to the Trash?")
        let question = CleanQuestion(pending, moveToTrash: false)
        #expect(question.destination == "Notes can be put back. The rest can't.")
        #expect(question.lines.map(\.names) == ["DerivedData for Atlas", "Notes"])
        #expect(question.lines.map(\.size) == [size, nil])
        #expect(question.deletes)
    }

    @Test
    func `ones that stay are in no title, and leave nothing else to clean`() {
        let folders = [self.folder("Locked", .unknown), self.folder("Old", .unknown)]
        let pending = self.pending(folders, parts: [.folder("/w/Atlas-abc")])
        #expect(CleanPrompt.title(for: pending, moveToTrash: true) == "Clean \(SizeText.of(kilobytes: 2_000_000))?")
        let question = CleanQuestion(pending, moveToTrash: true)
        #expect(question.lines.count == 1)
        #expect(question.cautions == ["Locked and Old stay, since Pengki can't read all of them."])
        #expect(CleanQuestion(pending, moveToTrash: false).destination == "None of it can be put back.")
        #expect(self.pending(folders, parts: [.compilationCache]).others == nil)
    }

    @Test
    func `past eight, a sentence names seven and counts the rest`() {
        let folders = (1...10).map { self.folder("F\($0)") }
        #expect(UnrecognizedNote(folders: folders).line?.names == "F1, F2, F3, F4, F5, F6, F7 and 3 more")
    }
}
