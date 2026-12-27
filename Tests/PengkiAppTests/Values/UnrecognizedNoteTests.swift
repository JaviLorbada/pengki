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
            #expect(CleanPrompt.message(for: pending, moveToTrash: moveToTrash) == "Notes goes to the Trash, so it "
                + "can be put back. Xcode didn't make it, and building doesn't bring it back.")
            #expect(!pending.deletes(moveToTrash: moveToTrash))
        }
    }

    @Test
    func `it says which were gone, beside those that go or stay`() {
        let old = self.folder("Old", .unknown, isGone: true)
        let note = UnrecognizedNote(folders: [old, self.folder("Notes")])
        #expect(note.subject == "Notes")
        #expect(note.text(othersAreDeleted: false) == "Notes goes to the Trash, so it can be put back. Xcode didn't "
            + "make it, and building doesn't bring it back. Old is already gone.")
        let two = UnrecognizedNote(folders: [old, self.folder("Drafts", .unknown, isGone: true)])
        #expect(two.subject == nil)
        #expect(two.text(othersAreDeleted: false) == "Old and Drafts are already gone.")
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
        #expect(note.text(othersAreDeleted: false) == "Atlas, Notes and Work go to the Trash, so they can be "
            + "put back. Xcode didn't make them, and building doesn't bring them back. Atlas is a git repository. "
            + "Work holds a git repository, client/api. Their edits and commits go too. Locked stays, "
            + "since Pengki can't read all of it.")
    }

    @Test
    func `it names every repository a folder holds, or counts those past eight`() {
        let inside = (1...8).map { "r\($0)" }
        let named = UnrecognizedNote(folders: [
            self.folder("Fork", .found(itself: true, inside: ["vendor"])),
            self.folder("Work", .found(itself: false, inside: Array(inside.prefix(7)))),
        ])
        #expect(named.text(othersAreDeleted: false).hasSuffix(
            "Fork is a git repository. Fork also holds a git "
                + "repository, vendor. Work holds 7 git repositories, r1, r2, r3, r4, r5, r6 and r7. Their edits "
                + "and commits go too.",
        ))

        let counted = UnrecognizedNote(folders: [
            self.folder("Fork", .found(itself: true, inside: ["vendor"])),
            self.folder("Work", .found(itself: false, inside: inside)),
        ])
        #expect(counted.text(othersAreDeleted: false).hasSuffix(
            "Fork is a git repository. Fork and Work hold 9 git "
                + "repositories. Their edits and commits go too.",
        ))
    }

    @Test
    func `with parts deleted for good, it says the folders still go to the Trash`() {
        let pending = self.pending([self.folder("Notes")], parts: [.folder("/w/Atlas-abc")])
        let size = SizeText.of(kilobytes: 2_000_000)
        #expect(CleanPrompt.title(for: pending, moveToTrash: true) == "Clean \(size) and Notes?")
        #expect(CleanPrompt.title(for: pending, moveToTrash: false)
            == "Delete \(size) for good, and move Notes to the Trash?")
        let message = CleanPrompt.message(for: pending, moveToTrash: false)
        #expect(message.hasPrefix("DerivedData for Atlas will be deleted and can't be put back."))
        #expect(message.contains("\n\nNotes still goes to the Trash, so it can be put back."))
        #expect(pending.deletes(moveToTrash: false))
    }

    @Test
    func `ones that stay are in no title, and leave nothing else to clean`() {
        let folders = [self.folder("Locked", .unknown), self.folder("Old", .unknown)]
        let pending = self.pending(folders, parts: [.folder("/w/Atlas-abc")])
        #expect(CleanPrompt.title(for: pending, moveToTrash: true) == "Clean \(SizeText.of(kilobytes: 2_000_000))?")
        #expect(CleanPrompt.message(for: pending, moveToTrash: true)
            .hasSuffix("\n\nLocked and Old stay, since Pengki can't read all of them."))
        #expect(self.pending(folders, parts: [.compilationCache]).others == nil)
    }

    @Test
    func `past eight, a sentence names seven and counts the rest`() {
        let folders = (1...10).map { self.folder("F\($0)") }
        #expect(UnrecognizedNote(folders: folders)
            .text(othersAreDeleted: false)
            .hasPrefix("F1, F2, F3, F4, F5, F6, F7 and 3 more go to the Trash"))
    }
}
