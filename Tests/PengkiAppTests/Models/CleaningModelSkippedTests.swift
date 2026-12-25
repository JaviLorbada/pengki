import PengkiKit
import Testing
@testable import PengkiApp

/// A clean of a whole item that took some of its folders and skipped others.
@MainActor
@Suite("Cleaning, with a folder skipped")
struct CleaningModelSkippedTests {
    @Test
    func `a folder a clean skipped stays on its row, and only the others count and come back`() async {
        let marks = FakeMarking()
        let folders = ["/Users/someone/App/node_modules", "/Users/someone/Site/node_modules"]
        let before = ItemResult(
            item: .nodeModules,
            paths: folders,
            kilobytes: 48,
            location: "",
            folderKilobytes: [folders[0]: 16, folders[1]: 32],
        )
        let rows = FakeScanRows([before], cleaner: FakeCleaner(skipping: [folders[0]]))
        let cleaning = CleaningModel(scan: rows, marks: marks, apps: FakeRunningApps(), moveToTrash: true)
        await cleaning.requestClean([.nodeModules])
        await Condition { cleaning.cleanNotice != nil }.met()
        #expect(rows.rows[.nodeModules]?.state == .measured)
        #expect(rows.rows[.nodeModules]?.result?.paths == [folders[0]])
        #expect(rows.rows[.nodeModules]?.kilobytes == 16)
        #expect(cleaning.trashedThisSession == 32)
        #expect(rows.warnings == ["Skipped \(folders[0])."])
        #expect(marks.cleanedItems == [.nodeModules])

        await cleaning.putBackParts(of: .nodeModules)
        #expect(rows.rows[.nodeModules]?.result == before)
        #expect(cleaning.trashedThisSession == 0)
    }
}
