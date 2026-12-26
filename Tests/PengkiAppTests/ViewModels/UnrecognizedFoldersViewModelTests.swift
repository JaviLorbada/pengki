import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Folders Xcode didn't make")
struct UnrecognizedFoldersViewModelTests {
    private let finder = RecordingFileRevealer()
    private let marks = FakeMarking()
    private let found = ItemResult(
        item: .derivedData,
        paths: [],
        kilobytes: 0,
        location: "~/Developer",
        unrecognized: [
            UnrecognizedFolder(path: "/Users/someone/Developer/Notes", isRepository: false),
            UnrecognizedFolder(path: "/Users/someone/Developer/atlas", isRepository: true),
        ],
    )

    private func folders(_ row: ScanRow) -> UnrecognizedFoldersViewModel {
        let scan = FakeScanResults()
        scan.tally = Tally(order: [row.item], rows: [row.item: row])
        return UnrecognizedFoldersViewModel(scan: scan, marks: self.marks, finder: self.finder)
    }

    @Test
    func `each goes by its name, in Finder's order, with its place and whether it is a repository`() {
        let folders = self.folders(ScanRow(item: .derivedData, state: .measured, result: self.found))
        let lines = folders.lines(of: .derivedData)
        #expect(lines.map(\.name) == ["atlas", "Notes"])
        #expect(lines.map(\.place) == ["~/Developer/atlas", "~/Developer/Notes"])
        #expect(lines.map(\.note) == ["Is a git repository", nil])
        #expect(lines.map(\.isFromLastScan) == [false, false])
        #expect(folders.lines(of: .nodeModules).isEmpty)
    }

    @Test
    func `the last scan's show until this one reaches DerivedData`() {
        let waiting = self.folders(ScanRow(item: .derivedData, state: .waiting, previous: self.found))
        #expect(waiting.lines(of: .derivedData).map(\.isFromLastScan) == [true, true])
        let measuring = self.folders(ScanRow(item: .derivedData, state: .measuring, previous: self.found))
        #expect(measuring.lines(of: .derivedData).isEmpty)
    }

    @Test
    func `revealing one shows that folder in Finder`() throws {
        let folders = self.folders(ScanRow(item: .derivedData, state: .measured, result: self.found))
        try folders.reveal(#require(folders.lines(of: .derivedData).first))
        #expect(self.finder.revealed == ["/Users/someone/Developer/atlas"])
    }

    @Test
    func `only this scan's can be ticked, and not once DerivedData was cleaned`() {
        let states: [(ScanRow, Bool)] = [
            (ScanRow(item: .derivedData, state: .measured, result: self.found), true),
            (ScanRow(item: .derivedData, state: .waiting, previous: self.found), false),
            (ScanRow(item: .derivedData, state: .cleaned, result: self.found), false),
        ]
        for (row, shows) in states {
            let folders = self.folders(row)
            let ticks = folders.lines(of: .derivedData).map { folders.showsTick($0, of: .derivedData) }
            #expect(ticks == [shows, shows])
        }
    }

    @Test
    func `each has a tick of its own, and it waits while a scan or a clean runs`() throws {
        let folders = self.folders(ScanRow(item: .derivedData, state: .measured, result: self.found))
        let lines = folders.lines(of: .derivedData)
        let atlas = try #require(lines.first)
        #expect(lines.allSatisfy { !folders.isMarked($0, of: .derivedData) })

        folders.press(atlas, of: .derivedData)
        #expect(lines.map { folders.isMarked($0, of: .derivedData) } == [true, false])
        #expect(self.marks.markedFolders(of: .derivedData) == [atlas.folder])
        #expect(self.marks.markedParts(of: .derivedData).isEmpty)
        folders.setMarked(atlas, of: .derivedData, false)
        #expect(self.marks.markedFolders(of: .derivedData).isEmpty)

        self.marks.canTickParts = false
        #expect(!folders.canTick)
        folders.press(atlas, of: .derivedData)
        #expect(!folders.isMarked(atlas, of: .derivedData))
    }

    @Test
    func `pressing one that can't be ticked reveals it, so the keyboard still can`() throws {
        let rows = [
            ScanRow(item: .derivedData, state: .waiting, previous: self.found),
            ScanRow(item: .derivedData, state: .cleaned, result: self.found),
        ]
        for row in rows {
            let folders = self.folders(row)
            try folders.press(#require(folders.lines(of: .derivedData).first), of: .derivedData)
        }
        #expect(self.finder.revealed == Array(repeating: "/Users/someone/Developer/atlas", count: 2))
        #expect(self.marks.markedFolders(of: .derivedData).isEmpty)
    }

    @Test(arguments: [FolderProtection.system, .archives, .tools, .tracked, .unreadable])
    func `one Pengki never cleans says why, has no tick, and pressing it reveals it`(
        protection: FolderProtection,
    ) throws {
        let archives = UnrecognizedFolder(path: "/w/Archives", isRepository: false, protection: protection)
        let found = ItemResult(
            item: .derivedData,
            paths: [],
            kilobytes: 0,
            location: "/w",
            unrecognized: [archives],
        )
        let folders = self.folders(ScanRow(item: .derivedData, state: .measured, result: found))
        let line = try #require(folders.lines(of: .derivedData).first)
        #expect(line.kept?.hasSuffix("so Pengki never cleans it") == true)
        #expect(!folders.showsTick(line, of: .derivedData))
        folders.press(line, of: .derivedData)
        #expect(self.marks.markedFolders(of: .derivedData).isEmpty)
        #expect(self.finder.revealed == ["/w/Archives"])
    }
}
