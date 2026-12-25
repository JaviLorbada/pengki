import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Folders Xcode didn't make")
struct UnrecognizedFoldersViewModelTests {
    private let finder = RecordingFileRevealer()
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
        return UnrecognizedFoldersViewModel(scan: scan, finder: self.finder)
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
}
