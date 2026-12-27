import PengkiKit
import Testing
@testable import PengkiApp

/// A clean of a whole item that took some of its folders and left others.
@MainActor
@Suite("Cleaning, with a folder left")
struct CleaningModelSkippedTests {
    @Test(arguments: [true, false])
    func `a folder a clean left stays on its row, and only the others count and come back`(skipped: Bool) async {
        let marks = FakeMarking()
        let folders = ["/Users/someone/App/node_modules", "/Users/someone/Site/node_modules"]
        let before = ItemResult(
            item: .nodeModules,
            paths: folders,
            kilobytes: 48,
            location: "",
            folderKilobytes: [folders[0]: 16, folders[1]: 32],
        )
        let rows = FakeScanRows(
            [before],
            cleaner: skipped
                ? FakeCleaner(skipping: [folders[0]])
                : FakeCleaner(failing: [folders[0]]),
        )
        let cleaning = CleaningModel(scan: rows, marks: marks, apps: FakeRunningApps(), moveToTrash: true)
        await cleaning.requestClean([.nodeModules])
        await Condition { cleaning.cleanNotice != nil }.met()
        #expect(rows.rows[.nodeModules]?.state == .measured)
        #expect(rows.rows[.nodeModules]?.result?.paths == [folders[0]])
        #expect(rows.rows[.nodeModules]?.kilobytes == 16)
        #expect(cleaning.trashedThisSession == 32)
        #expect(rows.took[.nodeModules] == 32, "the ring eats only what went")
        #expect(rows.rows[.nodeModules]?.share?.before == 48)
        #expect(rows.rows[.nodeModules]?.share?.taking == 32)
        #expect(rows.warnings == [skipped ? "Skipped \(folders[0])." : "Couldn't remove \(folders[0])."])
        #expect(marks.cleanedItems == [.nodeModules])

        await cleaning.putBackParts(of: .nodeModules)
        #expect(rows.rows[.nodeModules]?.result == before)
        #expect(cleaning.trashedThisSession == 0)
    }

    @Test
    func `the last count of a clean isn't left on the row for the next one to start from`() async throws {
        let folders = ["/Users/someone/App/node_modules", "/Users/someone/Site/node_modules"]
        let before = ItemResult(
            item: .nodeModules,
            paths: folders,
            kilobytes: 48,
            location: "",
            folderKilobytes: [folders[0]: 16, folders[1]: 32],
        )
        let rows = FakeScanRows([before], cleaner: FakeCleaner(failing: [folders[0]]))
        let cleaning = CleaningModel(scan: rows, marks: FakeMarking(), apps: FakeRunningApps(), moveToTrash: true)
        await cleaning.requestClean([.nodeModules])
        await Condition { cleaning.cleanNotice != nil }.met()
        // The count may still be on its way.
        try await Task.sleep(for: .milliseconds(300))
        #expect(rows.removed[.nodeModules] == nil)
    }

    @Test
    func `in a custom DerivedData location, a project that failed to go stays, and the rest counts`() async {
        let location = "/Users/someone/Builds"
        let atlas = "\(location)/Atlas-abc"
        let cache = "\(location)/ModuleCache.noindex"
        let project = DerivedDataProject(
            name: "Atlas/Atlas",
            status: .gone,
            kilobytes: 16,
            folder: atlas,
            workspacePath: "",
        )
        let before = ItemResult(
            item: .derivedData,
            paths: [atlas, cache],
            kilobytes: 48,
            location: "",
            derivedData: DerivedDataBreakdown(moduleCacheKilobytes: 32, projects: [project]),
            folderKilobytes: [atlas: 16, cache: 32],
        )
        let rows = FakeScanRows([before], cleaner: FakeCleaner(failing: [atlas]))
        let cleaning = CleaningModel(scan: rows, marks: FakeMarking(), apps: FakeRunningApps(), moveToTrash: true)
        await cleaning.requestClean([.derivedData])
        await Condition { cleaning.cleanNotice != nil }.met()
        #expect(rows.rows[.derivedData]?.state == .measured)
        #expect(rows.rows[.derivedData]?.result?.paths == [atlas])
        #expect(rows.rows[.derivedData]?.kilobytes == 16)
        #expect(cleaning.lastPartsClean(of: .derivedData)?.parts == [.moduleCache])
        #expect(cleaning.trashedThisSession == 32)
    }

    @Test
    func `in a custom DerivedData location, what went of Other counts and comes back when the rest stays`() async {
        let location = "/Users/someone/Builds"
        let folders = ["\(location)/SDKStatCaches.noindex", "\(location)/SymbolCache.noindex"]
        let sizes: [String: Int64] = [folders[0]: 16, folders[1]: 32]
        let before = ItemResult(
            item: .derivedData,
            paths: folders,
            kilobytes: 48,
            location: "",
            derivedData: DerivedDataBreakdown(otherKilobytes: 48, otherFolders: sizes),
            folderKilobytes: sizes,
        )
        let rows = FakeScanRows([before], cleaner: FakeCleaner(failing: [folders[0]]))
        let marks = FakeMarking()
        marks.parts[.derivedData] = [.other]
        let cleaning = CleaningModel(scan: rows, marks: marks, apps: FakeRunningApps(), moveToTrash: true)
        await cleaning.requestClean([.derivedData])
        await Condition { cleaning.cleanNotice != nil }.met()
        #expect(rows.rows[.derivedData]?.result?.paths == [folders[0]])
        #expect(rows.rows[.derivedData]?.kilobytes == 16)
        #expect(rows.rows[.derivedData]?.result?.derivedData?.otherKilobytes == 16)
        #expect(cleaning.lastPartsClean(of: .derivedData)?.summary == "1 part")
        #expect(cleaning.trashedThisSession == 32)
        #expect(marks.markedParts(of: .derivedData).isEmpty)

        await cleaning.putBackParts(of: .derivedData)
        #expect(rows.rows[.derivedData]?.result == before)
        #expect(cleaning.trashedThisSession == 0)
    }
}
