import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Kept folders")
struct KeptFoldersViewModelTests {
    private let ferris = KeptFolder(
        path: "/Users/someone/Developer/ferris/target",
        repository: "/Users/someone/Developer/ferris/target/debug/zlib",
        kilobytes: 8192,
    )
    private let ledger = KeptFolder(
        path: "/Users/someone/Developer/Ledger/target",
        repository: "/Users/someone/Developer/Ledger/target",
        kilobytes: 1024,
    )
    private let marks = FakeMarking()

    private var found: ItemResult {
        ItemResult(item: .cargoBuilds, paths: [], kilobytes: 0, location: "", kept: [self.ferris, self.ledger])
    }

    private func kept(_ row: ScanRow) -> (KeptFoldersViewModel, FakeScanResults) {
        let scan = FakeScanResults()
        scan.tally = Tally(order: [row.item], rows: [row.item: row])
        return (KeptFoldersViewModel(scan: scan, marks: self.marks), scan)
    }

    @Test
    func `each kept folder goes by its project, with its size, its path and why it was kept`() {
        let (kept, _) = self.kept(ScanRow(item: .cargoBuilds, state: .measured, result: self.found))
        let lines = kept.lines(of: .cargoBuilds)
        #expect(lines.map(\.name) == ["ferris", "Ledger"])
        #expect(lines.map(\.size) == ["8 MB", "1 MB"])
        #expect(lines.map(\.path) == ["~/Developer/ferris/target", "~/Developer/Ledger/target"])
        #expect(lines.map(\.reason) == ["Holds a git repository, debug/zlib", "Is a git repository"])
        #expect(lines.map(\.part) == [.folder(self.ferris.path), .folder(self.ledger.path)])
        #expect(kept.lines(of: .nodeModules).isEmpty)
    }

    @Test
    func `in DerivedData one goes by its project, or by its own name in the rest, which goes with it`() {
        let folders = ["/dd/Kite-abc", "/dd/SourcePackages"]
        let kite = DerivedDataProject(
            name: "kite-1/Kite",
            status: .gone,
            kilobytes: 8,
            folder: folders[0],
            workspacePath: "/w/kite-1/Kite.xcodeproj",
        )
        let result = ItemResult(
            item: .derivedData,
            paths: ["/dd"],
            kilobytes: 12,
            location: "",
            derivedData: DerivedDataBreakdown(
                otherKilobytes: 4,
                otherFolders: [folders[1]: 4],
                projects: [kite],
            ),
            kept: folders.map { KeptFolder(path: $0, repository: "\($0)/checkouts/parser", kilobytes: 4) },
        )
        let (kept, _) = self.kept(ScanRow(item: .derivedData, state: .measured, result: result))
        let lines = kept.lines(of: .derivedData)
        #expect(lines.map(\.id) == folders)
        #expect(lines.map(\.name) == ["kite-1", "SourcePackages"])
        #expect(lines.map(\.part) == [.folder(folders[0]), .other])

        var rest = result
        rest.kept?.removeFirst()
        let (one, _) = self.kept(ScanRow(item: .derivedData, state: .measured, result: rest))
        #expect(one.warning(for: .derivedData)
            == "The rest of DerivedData has a git repository. Check it before you clean.")
    }

    @Test
    func `the row warns of one kept folder by name, and of several by count`() {
        let (two, _) = self.kept(ScanRow(item: .cargoBuilds, state: .measured, result: self.found))
        #expect(two.warning(for: .cargoBuilds) == "2 folders have a git repository. Check them before you clean.")

        let one = ItemResult(item: .cargoBuilds, paths: [], kilobytes: 0, location: "", kept: [self.ferris])
        let (single, _) = self.kept(ScanRow(item: .cargoBuilds, state: .measured, result: one))
        #expect(single.warning(for: .cargoBuilds) == "ferris/target has a git repository. Check it before you clean.")

        let plain = ItemResult(.cargoBuilds, kilobytes: 4)
        let (none, _) = self.kept(ScanRow(item: .cargoBuilds, state: .measured, result: plain))
        #expect(none.warning(for: .cargoBuilds) == nil)
        let (measuring, _) = self.kept(ScanRow(item: .cargoBuilds, state: .measuring, previous: self.found))
        #expect(measuring.warning(for: .cargoBuilds) == nil)
    }

    @Test
    func `for a cache or a project the row warns of a worktree's commits, and the list says to push them`() {
        let cache = "/Users/someone/Library/Caches/org.swift.swiftpm"
        let fix = "/Users/someone/Fix"
        let warning = { (worktrees: [[String]]) in
            let kept = worktrees.map { KeptFolder(path: cache, repository: cache, kilobytes: 8, worktrees: $0) }
            let result = ItemResult(item: .swiftpmCache, paths: [cache], kilobytes: 8, location: "", kept: kept)
            return self.kept(ScanRow(item: .swiftpmCache, state: .measured, result: result)).0
        }
        let one = warning([[fix]])
        #expect(one.warning(for: .swiftpmCache)
            == "The SwiftPM cache has a git worktree's commits. Check it before you clean.")
        #expect(one.lines(of: .swiftpmCache).map(\.name) == ["SwiftPM cache"])
        #expect(one.lines(of: .swiftpmCache).map(\.path) == ["~/Library/Caches/org.swift.swiftpm"])
        #expect(one.lines(of: .swiftpmCache).map(\.reason) == ["Has the commits of a git worktree, ~/Fix"])
        #expect(one.advice(for: .swiftpmCache).hasSuffix("Push them before you clean."))
        #expect(warning([[fix], []]).warning(for: .swiftpmCache)
            == "2 folders have or may have a git worktree's commits. Check them before you clean.")
        #expect(warning([[fix], [fix]]).warning(for: .swiftpmCache)
            == "2 folders have a git worktree's commits. Check them before you clean.")
        #expect(warning([[], []]).warning(for: .swiftpmCache)
            == "2 folders may have a git worktree's commits. Check them before you clean.")
        let unread = warning([[]])
        #expect(unread.warning(for: .swiftpmCache)
            == "The SwiftPM cache may have a git worktree's commits. Check it before you clean.")
        #expect(one.advice(for: .swiftpmCache).contains("which is here"))
        #expect(!unread.advice(for: .swiftpmCache).contains("which is here"), "Pengki found none")

        let (builds, _) = self.kept(ScanRow(item: .cargoBuilds, state: .measured, result: self.found))
        #expect(builds.advice(for: .cargoBuilds).hasSuffix("Check one before you clean it."))
    }

    @Test
    func `Xcode's package checkouts go by the item's name, or by their place where there are several`() {
        let caches = ["Acme", "Orbit"].map { "/Users/someone/Library/Caches/\($0)/SourcePackages" }
        let model = { (paths: [String], worktrees: [String]) in
            let kept = KeptFolder(path: caches[0], repository: caches[0], kilobytes: 8, worktrees: worktrees)
            let result = ItemResult(item: .sourcePackages, paths: paths, kilobytes: 8, location: "", kept: [kept])
            return self.kept(ScanRow(item: .sourcePackages, state: .measured, result: result)).0
        }
        let one = model([caches[0]], ["/Users/someone/Fix"])
        #expect(one.warning(for: .sourcePackages)
            == "The package checkouts have a git worktree's commits. Check them before you clean.")
        #expect(one.lines(of: .sourcePackages).map(\.name) == ["Package checkouts"])
        #expect(model([caches[0]], []).warning(for: .sourcePackages)
            == "The package checkouts may have a git worktree's commits. Check them before you clean.")

        let several = model(caches, ["/Users/someone/Fix"])
        #expect(several.warning(for: .sourcePackages)
            == "Acme/SourcePackages has a git worktree's commits. Check it before you clean.")
        #expect(several.lines(of: .sourcePackages).map(\.name) == ["Acme"])
    }

    @Test
    func `the last scan's show dimmed until this one measures them, and only this scan's can be ticked`() {
        let (measured, _) = self.kept(ScanRow(item: .cargoBuilds, state: .measured, result: self.found))
        #expect(measured.showsTicks(for: .cargoBuilds))

        let (waiting, _) = self.kept(ScanRow(item: .cargoBuilds, state: .waiting, previous: self.found))
        #expect(waiting.lines(of: .cargoBuilds).count == 2)
        #expect(!waiting.showsTicks(for: .cargoBuilds))

        let (measuring, _) = self.kept(ScanRow(item: .cargoBuilds, state: .measuring, previous: self.found))
        #expect(measuring.lines(of: .cargoBuilds).isEmpty)
    }

    @Test
    func `its box and Space tick a folder to clean and untick it, and wait while parts can't be ticked`() throws {
        let (kept, _) = self.kept(ScanRow(item: .cargoBuilds, state: .measured, result: self.found))
        let line = try #require(kept.lines(of: .cargoBuilds).first)
        #expect(kept.canTick)
        #expect(!kept.isMarked(line, of: .cargoBuilds))

        kept.setMarked(line, of: .cargoBuilds, true)
        #expect(self.marks.markedParts(of: .cargoBuilds) == [.folder(self.ferris.path)])
        #expect(kept.isMarked(line, of: .cargoBuilds))
        kept.setMarked(line, of: .cargoBuilds, false)
        #expect(self.marks.markedParts(of: .cargoBuilds).isEmpty)

        kept.toggle(line, of: .cargoBuilds)
        #expect(kept.isMarked(line, of: .cargoBuilds))
        kept.toggle(line, of: .cargoBuilds)
        #expect(!kept.isMarked(line, of: .cargoBuilds))

        self.marks.canTickParts = false
        #expect(!kept.canTick)
        kept.toggle(line, of: .cargoBuilds)
        #expect(!kept.isMarked(line, of: .cargoBuilds))
    }
}
