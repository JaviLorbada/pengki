import PengkiKit
import Testing
@testable import PengkiApp

/// What `CleaningModel` keeps to put back once a scan replaced the rows, with
/// a cleaner that never touches the disk.
@MainActor
@Suite("What was cleaned before the last scan")
struct EarlierCleansTests {
    private let result = ItemResult(
        item: .nodeModules,
        paths: ["/w/api", "/w/web"],
        kilobytes: 48,
        location: "/w",
        folderKilobytes: ["/w/api": 16, "/w/web": 32],
    )

    private func measured(_ result: ItemResult) -> ScanRow {
        ScanRow(item: result.item, state: .measured, result: result)
    }

    /// The row with all of `result` in the Trash.
    private func cleaned(_ result: ItemResult) async -> ScanRow {
        var row = self.measured(result)
        row.state = .cleaned
        row.outcome = await FakeCleaner().clean(result, mode: .trash, progress: nil)
        return row
    }

    @Test
    func `a row with nothing in the Trash keeps nothing`() {
        let earlier = EarlierCleans(scan: FakeScanRows([self.result]))
        earlier.keep(.nodeModules, parts: nil, folders: nil)
        #expect(earlier.offered(of: .nodeModules).isEmpty)
    }

    @Test
    func `what came back is off it, and the item is measured again; what couldn't stays`() async throws {
        let rows = FakeScanRows([self.result], cleaner: FakeCleaner(strays: ["/w/api"]))
        let earlier = EarlierCleans(scan: rows)
        rows.rows[.nodeModules] = await self.cleaned(self.result)
        earlier.keep(.nodeModules, parts: nil, folders: nil)
        rows.rows[.nodeModules] = self.measured(ItemResult(.nodeModules, kilobytes: 0))
        rows.foundAgain[.nodeModules] = ItemResult(.nodeModules, kilobytes: 40)

        let clean = try #require(earlier.offered(of: .nodeModules).first)
        #expect(clean.folders == ["/w/api", "/w/web"])
        var setApart = 0
        let putBack = try #require(await earlier.putBack(clean, of: .nodeModules) { setApart += 1 })
        #expect(putBack.restored == ["/w/web"])
        #expect(clean.kilobytes(of: putBack.restored) == 32)
        #expect(setApart == 1)
        #expect(rows.rows[.nodeModules]?.kilobytes == 40, "what is there now, not the sum of two scans")
        #expect(!rows.isCleaning)

        let left = try #require(earlier.offered(of: .nodeModules).first)
        #expect(left.sentence == "Moved 1 folder to the Trash earlier, \(SizeText.of(kilobytes: 16)).")
        #expect(left.left(after: PutBackOutcome(failed: ["/w/api"], missing: ["/w/api"])) == nil)
    }

    @Test
    func `nothing moves while a scan has the rows`() async throws {
        let rows = FakeScanRows([self.result])
        let earlier = EarlierCleans(scan: rows)
        rows.rows[.nodeModules] = await self.cleaned(self.result)
        earlier.keep(.nodeModules, parts: nil, folders: nil)
        rows.rows[.nodeModules] = self.measured(self.result)
        rows.isScanning = true
        let clean = try #require(earlier.offered(of: .nodeModules).first)
        #expect(await earlier.putBack(clean, of: .nodeModules) {} == nil)
        #expect(rows.cleaner.putBacks == 0)
        #expect(earlier.offered(of: .nodeModules).count == 1)
    }

    @Test
    func `a folder inside one that went later waits for it, until that one couldn't come back`() async throws {
        let rows = FakeScanRows([self.result], cleaner: FakeCleaner(strays: ["/w/api"]))
        let earlier = EarlierCleans(scan: rows)
        let inside = ItemResult(item: .nodeModules, paths: ["/w/api/x"], kilobytes: 8, location: "/w")
        rows.rows[.nodeModules] = await self.cleaned(inside)
        earlier.keep(.nodeModules, parts: nil, folders: nil)
        rows.rows[.nodeModules] = await self.cleaned(self.result)
        #expect(earlier.offered(of: .nodeModules).isEmpty, "the row's own Put Back comes first")

        earlier.keep(.nodeModules, parts: nil, folders: nil)
        rows.rows[.nodeModules] = self.measured(self.result)
        #expect(earlier.offered(of: .nodeModules).map(\.folders) == [["/w/api", "/w/web"]])
        let clean = try #require(earlier.offered(of: .nodeModules).first)
        _ = await earlier.putBack(clean, of: .nodeModules) {}
        #expect(earlier.offered(of: .nodeModules).map(\.folders) == [["/w/api"], ["/w/api/x"]])
    }
}
