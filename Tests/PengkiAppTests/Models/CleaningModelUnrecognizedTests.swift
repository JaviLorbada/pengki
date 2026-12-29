import PengkiKit
import Testing
@testable import PengkiApp

/// Cleaning folders Xcode didn't make, ticked in DerivedData's inspector,
/// with fakes: nothing touches the disk.
@MainActor
@Suite("Cleaning folders Xcode didn't make")
struct CleaningModelUnrecognizedTests {
    private let notes = UnrecognizedFolder(path: "/w/Notes", isRepository: false)
    private let atlas = UnrecognizedFolder(path: "/w/Atlas", isRepository: true)
    private let marks = FakeMarking()

    private func rows(
        paths: [String] = ["/w/App-abc"],
        failing: Set<String> = [],
        strays: Set<String> = [],
    ) -> FakeScanRows {
        let rows = FakeScanRows([ItemResult(
            item: .derivedData,
            paths: paths,
            kilobytes: paths.isEmpty ? 0 : 64,
            location: "/w",
            folderKilobytes: Dictionary(uniqueKeysWithValues: paths.map { ($0, 64) }),
            unrecognized: [self.atlas, self.notes],
        )], cleaner: FakeCleaner(failing: failing, strays: strays))
        rows.repositories = [self.atlas.path: .found(itself: true, inside: []), self.notes.path: .notFound]
        return rows
    }

    private func cleaning(
        _ rows: FakeScanRows,
        apps: FakeRunningApps = FakeRunningApps(),
        moveToTrash: Bool = true,
    ) -> CleaningModel {
        CleaningModel(scan: rows, marks: self.marks, apps: apps, moveToTrash: moveToTrash)
    }

    private func asked(_ cleaning: CleaningModel) async throws -> PendingClean {
        await cleaning.requestCleanParts(of: .derivedData)
        await Condition { cleaning.pendingClean != nil }.met()
        return try #require(cleaning.pendingClean)
    }

    @Test(arguments: [true, false])
    func `ticked ones always ask, then go to the Trash, and Put Back returns them`(moveToTrash: Bool) async throws {
        // Nothing here was Xcode's, so the row has nothing else to clean.
        let rows = self.rows(paths: [])
        let cleaning = self.cleaning(rows, moveToTrash: moveToTrash)
        self.marks.folders = [.derivedData: [self.notes, self.atlas]]
        let pending = try await self.asked(cleaning)
        #expect(pending.folders.map(\.name) == ["Atlas", "Notes"])
        #expect(pending.folders.map(\.repository) == [.found(itself: true, inside: []), .notFound])
        #expect(rows.cleansBegun == 0, "nothing goes before the answer")

        await cleaning.confirmClean(pending)
        #expect(rows.cleaner.told == rows.repositories, "the clean knows what the question said")
        #expect(rows.rows[.derivedData]?.result?.unrecognized == [])
        #expect(self.marks.markedFolders(of: .derivedData).isEmpty)
        #expect(cleaning.unrecognizedCleans[.derivedData]?.summary == "2 folders")
        #expect(cleaning.trashedThisSession == 0)
        #expect(cleaning.deletedThisSession == 0)

        await cleaning.putBackFolders(of: .derivedData)
        #expect(rows.rows[.derivedData]?.result?.unrecognized == [self.atlas, self.notes])
        #expect(rows.rows[.derivedData]?.result?.paths == [])
        #expect(cleaning.unrecognizedCleans.isEmpty)
        #expect(!rows.isCleaning)
    }

    @Test
    func `one that can't come back stays to put back, and the notice says what stands there`() async throws {
        let rows = self.rows(strays: [self.notes.path])
        let cleaning = self.cleaning(rows)
        self.marks.folders = [.derivedData: [self.notes, self.atlas]]
        try await cleaning.confirmClean(self.asked(cleaning))

        await cleaning.putBackFolders(of: .derivedData)
        #expect(rows.rows[.derivedData]?.result?.unrecognized == [self.atlas])
        #expect(cleaning.unrecognizedCleans[.derivedData]?.summary == "1 folder")
        #expect(cleaning.cleanNotice == .notPutBack([], strays: [self.notes.path]))
    }

    @Test
    func `cleaning only them leaves what Xcode made, and cleaning that leaves them`() async throws {
        let rows = self.rows()
        let cleaning = self.cleaning(rows)
        self.marks.folders = [.derivedData: [self.notes]]
        try await cleaning.confirmClean(self.asked(cleaning))
        #expect(rows.cleaner.cleaned.isEmpty, "neither the item nor a part of it")
        #expect(rows.rows[.derivedData]?.result?.paths == ["/w/App-abc"])
        #expect(rows.rows[.derivedData]?.result?.unrecognized == [self.atlas])

        self.marks.folders = [.derivedData: [self.atlas]]
        await cleaning.requestClean([.derivedData])
        await Condition { rows.rows[.derivedData]?.state == .cleaned }.met()
        #expect(rows.rows[.derivedData]?.result?.unrecognized == [self.atlas])

        // Its row is cleaned now, so a tick left on it does nothing.
        await cleaning.requestCleanParts(of: .derivedData)
        #expect(cleaning.pendingClean == nil)
        #expect(!cleaning.isChecking)
    }

    @Test
    func `parts ticked with them go too, and with Xcode open the others are the folders`() async throws {
        let rows = self.rows()
        let cleaning = self.cleaning(rows, apps: FakeRunningApps([.xcode]))
        self.marks.folders = [.derivedData: [self.notes]]
        self.marks.parts = [.derivedData: [.compilationCache]]
        let pending = try await self.asked(cleaning)
        guard case .quitApps = pending.stage else {
            Issue.record("expected to be asked to quit Xcode")
            return
        }

        #expect(pending.others?.parts == [])
        cleaning.cleanSkippingXcodeItems(pending)
        await Condition { cleaning.pendingClean != nil }.met()
        let others = try #require(cleaning.pendingClean)
        #expect(others.parts.isEmpty)
        #expect(!others.takesWholeItems)
        await cleaning.confirmClean(others)
        #expect(rows.cleaner.cleaned.isEmpty, "never the whole item for want of parts")
        #expect(rows.rows[.derivedData]?.result?.unrecognized == [self.atlas])
    }

    @Test
    func `quitting Xcode for the parts keeps the folders in the question and the clean`() async throws {
        let rows = self.rows()
        let cleaning = self.cleaning(rows, apps: FakeRunningApps([.xcode]))
        self.marks.folders = [.derivedData: [self.notes]]
        self.marks.parts = [.derivedData: [.compilationCache]]
        let quit = try await self.asked(cleaning)
        await cleaning.quitAppsAndClean(quit)
        await Condition { cleaning.pendingClean != nil }.met()
        let pending = try #require(cleaning.pendingClean)
        #expect(pending.folders.map(\.name) == ["Notes"])
        #expect(pending.parts == [.compilationCache])

        await cleaning.confirmClean(pending)
        #expect(rows.cleaner.cleaned == [.derivedData])
        #expect(cleaning.partsCleans[.derivedData]?.parts == [.compilationCache])
        #expect(rows.cleaner.told == [self.notes.path: .notFound])
        #expect(rows.rows[.derivedData]?.result?.unrecognized == [self.atlas])
    }

    @Test
    func `a scan that found something else since the question cleans none of them`() async throws {
        let rows = self.rows()
        let cleaning = self.cleaning(rows)
        self.marks.folders = [.derivedData: [self.notes]]
        let pending = try await self.asked(cleaning)
        let rescanned = try #require(rows.rows[.derivedData]?.result)
            .restoring(UnrecognizedFolder(path: "/w/New", isRepository: false))
        rows.rows[.derivedData]?.result = rescanned

        await cleaning.confirmClean(pending)
        #expect(cleaning.cleanNotice == .rowsTaken)
        #expect(rows.cleaner.told.isEmpty)
        #expect(rows.cleaner.cleaned.isEmpty)
        #expect(!rows.isCleaning)
    }

    @Test
    func `cleaning another keeps the first one's Put Back`() async throws {
        let rows = self.rows()
        let cleaning = self.cleaning(rows)
        for folder in [self.notes, self.atlas] {
            self.marks.folders = [.derivedData: [folder]]
            try await cleaning.confirmClean(self.asked(cleaning))
        }
        #expect(cleaning.unrecognizedCleans[.derivedData]?.summary == "2 folders")

        await cleaning.putBackFolders(of: .derivedData)
        #expect(rows.rows[.derivedData]?.result?.unrecognized == [self.atlas, self.notes])
        #expect(cleaning.unrecognizedCleans.isEmpty)
    }

    @Test
    func `with only one Pengki can't read all of, it says why and asks nothing`() async throws {
        let rows = self.rows()
        rows.repositories[self.notes.path] = .unknown
        let cleaning = self.cleaning(rows)
        self.marks.folders = [.derivedData: [self.notes]]
        await cleaning.requestCleanParts(of: .derivedData)
        #expect(cleaning.cleanNotice?.message.contains("Skipped /w/Notes: Pengki can't read all of it") == true)
        #expect(cleaning.pendingClean == nil)
        #expect(rows.cleansBegun == 0)

        cleaning.dismissCleanNotice()
        // Beside one that can go, the question says it stays.
        self.marks.folders = [.derivedData: [self.notes, self.atlas]]
        let pending = try await self.asked(cleaning)
        #expect(CleanQuestion(pending, moveToTrash: true)
            .cautions
            .contains("Notes stays, since Pengki can't read all of it."))
    }

    @Test
    func `stopping the search, or unticking during it, asks nothing`() async {
        let rows = self.rows()
        rows.repositories = [:]
        let cleaning = self.cleaning(rows)
        self.marks.folders = [.derivedData: [self.notes]]
        let stopped = Task {
            await cleaning.requestCleanParts(of: .derivedData)
        }
        await Condition { cleaning.isChecking }.met()
        cleaning.stopChecking()
        await stopped.value
        #expect(cleaning.pendingClean == nil)
        #expect(!cleaning.isChecking)

        let unticked = Task {
            await cleaning.requestCleanParts(of: .derivedData)
        }
        await Condition { cleaning.isChecking }.met()
        self.marks.folders = [:]
        rows.repositories = [self.notes.path: .notFound]
        await unticked.value
        #expect(cleaning.pendingClean == nil)
    }

    @Test
    func `one that couldn't go stays listed and ticked, with why`() async throws {
        let rows = self.rows(failing: [self.notes.path])
        let cleaning = self.cleaning(rows)
        self.marks.folders = [.derivedData: [self.notes, self.atlas]]
        try await cleaning.confirmClean(self.asked(cleaning))
        #expect(rows.rows[.derivedData]?.result?.unrecognized == [self.notes])
        #expect(self.marks.markedFolders(of: .derivedData) == [self.notes])
        #expect(cleaning.cleanNotice?.message.contains("Couldn't remove /w/Notes.") == true)
        #expect(cleaning.unrecognizedCleans[.derivedData]?.summary == "1 folder")
    }
}
