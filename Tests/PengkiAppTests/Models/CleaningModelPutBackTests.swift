import PengkiKit
import Testing
@testable import PengkiApp

/// Put Back of a folder inside one that went later, once that one was tried
/// and couldn't come, with fakes: nothing touches the disk.
@MainActor
@Suite("Put Back inside a folder that couldn't come back")
struct CleaningModelPutBackTests {
    private let marks = FakeMarking()
    private let inside = ItemResult(
        item: .nodeModules,
        paths: ["/w/api/x", "/w/api/y"],
        kilobytes: 8,
        location: "/w",
        folderKilobytes: ["/w/api/x": 4, "/w/api/y": 4],
    )
    private let outside = ItemResult(
        item: .nodeModules,
        paths: ["/w/api", "/w/web"],
        kilobytes: 48,
        location: "/w",
        folderKilobytes: ["/w/api": 16, "/w/web": 32],
    )

    /// Two folders inside `/w/api`, each cleaned before a scan of its own;
    /// then a scan that found the ones around them. `/w/api` can't come back.
    private func scannedTwice() async -> (CleaningModel, FakeScanRows) {
        let rows = FakeScanRows([self.inside], cleaner: FakeCleaner(strays: ["/w/api"]))
        let cleaning = CleaningModel(scan: rows, marks: self.marks, apps: FakeRunningApps(), moveToTrash: true)
        for folder in self.inside.paths {
            await self.clean(folder, in: cleaning, rows)
            self.scan(self.inside, cleaning, rows)
        }
        self.scan(self.outside, cleaning, rows)
        return (cleaning, rows)
    }

    private func scan(_ result: ItemResult, _ cleaning: CleaningModel, _ rows: FakeScanRows) {
        cleaning.reset()
        rows.rows[.nodeModules] = ScanRow(item: .nodeModules, state: .measured, result: result)
    }

    private func clean(_ folder: String, in cleaning: CleaningModel, _ rows: FakeScanRows) async {
        self.marks.parts = [.nodeModules: [.folder(folder)]]
        await cleaning.requestCleanParts(of: .nodeModules)
        await Condition { cleaning.partsCleans[.nodeModules] != nil && !rows.isCleaning }.met()
    }

    private func offered(_ cleaning: CleaningModel) -> [[String]] {
        cleaning.earlierCleans(of: .nodeModules).map(\.folders)
    }

    @Test
    func `the whole item's Put Back, once it couldn't, holds back no older one, after a scan too`() async throws {
        let (cleaning, rows) = await self.scannedTwice()
        let api = ItemResult(item: .nodeModules, paths: ["/w/api"], kilobytes: 16, location: "/w")
        self.scan(api, cleaning, rows)
        await cleaning.requestClean([.nodeModules])
        await Condition { rows.rows[.nodeModules]?.state == .cleaned && !rows.isCleaning }.met()
        #expect(self.offered(cleaning).isEmpty, "the row's own Put Back comes first")

        await cleaning.putBack(.nodeModules)
        #expect(self.offered(cleaning) == [["/w/api/y"], ["/w/api/x"]])

        // One coming back sets the row's own clean apart, as a scan does.
        try await cleaning.putBack(#require(cleaning.earlierCleans(of: .nodeModules).first), of: .nodeModules)
        #expect(self.offered(cleaning) == [["/w/api"], ["/w/api/x"]])
        self.scan(api, cleaning, rows)
        #expect(self.offered(cleaning) == [["/w/api"], ["/w/api/x"]])
    }

    @Test
    func `nor does what stayed in the Trash when only some of the item came back`() async {
        let (cleaning, rows) = await self.scannedTwice()
        await cleaning.requestClean([.nodeModules])
        await Condition { rows.rows[.nodeModules]?.state == .cleaned && !rows.isCleaning }.met()
        await cleaning.putBack(.nodeModules)
        #expect(self.offered(cleaning) == [["/w/api/y"], ["/w/api/x"]])
        self.scan(self.outside, cleaning, rows)
        #expect(self.offered(cleaning) == [["/w/api"], ["/w/api/y"], ["/w/api/x"]])
    }

    @Test(arguments: [false, true])
    func `nor does a part, once it was tried`(tried: Bool) async {
        let (cleaning, rows) = await self.scannedTwice()
        await self.clean("/w/api", in: cleaning, rows)
        if tried {
            await cleaning.putBackParts(of: .nodeModules)
        }
        self.scan(self.outside, cleaning, rows)
        #expect(self.offered(cleaning) == (tried ? [["/w/api"], ["/w/api/y"], ["/w/api/x"]] : [["/w/api"]]))
    }

    @Test(arguments: [false, true])
    func `nor does a folder Xcode didn't make, once it was tried`(tried: Bool) async throws {
        let notes = UnrecognizedFolder(path: "/w/Notes", isRepository: false)
        let app = ItemResult(item: .derivedData, paths: ["/w/Notes/App"], kilobytes: 8, location: "/w")
        let rows = FakeScanRows([app], cleaner: FakeCleaner(strays: [notes.path]))
        rows.repositories = [notes.path: .notFound]
        let cleaning = CleaningModel(scan: rows, marks: self.marks, apps: FakeRunningApps(), moveToTrash: true)
        await cleaning.requestClean([.derivedData])
        await Condition { rows.rows[.derivedData]?.state == .cleaned && !rows.isCleaning }.met()
        cleaning.reset()
        let found = ItemResult(item: .derivedData, paths: [], kilobytes: 0, location: "/w", unrecognized: [notes])
        rows.rows[.derivedData] = ScanRow(item: .derivedData, state: .measured, result: found)

        self.marks.folders = [.derivedData: [notes]]
        await cleaning.requestCleanParts(of: .derivedData)
        await Condition { cleaning.pendingClean != nil }.met()
        try await cleaning.confirmClean(#require(cleaning.pendingClean))
        if tried {
            await cleaning.putBackFolders(of: .derivedData)
        }
        cleaning.reset()
        let offered = cleaning.earlierCleans(of: .derivedData).map(\.folders)
        #expect(offered == (tried ? [["/w/Notes"], ["/w/Notes/App"]] : [["/w/Notes"]]))
    }
}
