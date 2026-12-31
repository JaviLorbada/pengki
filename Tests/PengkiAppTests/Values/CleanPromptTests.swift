import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Clean prompt")
struct CleanPromptTests {
    private let derivedData = ItemResult(
        item: .derivedData,
        paths: ["/dd"],
        kilobytes: 1000,
        location: "~/dd",
        derivedData: DerivedDataBreakdown(
            compilationCacheKilobytes: 400,
            moduleCacheKilobytes: 50,
            otherKilobytes: 10,
            projects: [
                Self.project("Atlas", 300),
                Self.project("Kite", 200),
                Self.project("Orbit", 30),
                Self.project("Vega", 10),
            ],
        ),
    )
    private let builds = ItemResult(
        item: .swiftpmBuilds,
        paths: ["/code/A/.build", "/code/B/.build", "/code/C/.build", "/code/D/.build"],
        kilobytes: 100,
        location: "~/code",
        folderKilobytes: ["/code/A/.build": 40, "/code/B/.build": 30, "/code/C/.build": 20, "/code/D/.build": 10],
    )

    static func project(_ name: String, _ kilobytes: Int64) -> DerivedDataProject {
        DerivedDataProject(
            name: "\(name)/\(name)",
            status: .built("2026-11-14"),
            kilobytes: kilobytes,
            folder: "/dd/\(name)-abc",
            workspacePath: "/code/\(name)/\(name).xcodeproj",
        )
    }

    private func question(_ parts: Set<ItemPart>, in result: ItemResult, xcodeOpen: Bool = false) -> PendingClean {
        CleanPrompt.partsQuestion(parts, of: result.item, in: result, xcodeOpen: xcodeOpen, stage: .confirm)
    }

    @Test
    func `projects of DerivedData are named up to three, and counted past that`() {
        let two = self.question([.folder("/dd/Kite-abc"), .folder("/dd/Atlas-abc")], in: self.derivedData)
        #expect(two.partsSubject == "DerivedData for Atlas and Kite")
        #expect(!two.partsPlural)

        let projects = self.derivedData.derivedData?.projects.map { ItemPart.folder($0.folder) } ?? []
        let all = self.question(Set(projects), in: self.derivedData)
        #expect(all.partsSubject == "DerivedData for 4 projects")
        #expect(!all.partsPlural)
    }

    @Test
    func `other parts are named up to three, largest first, with those that need Xcode closed`() {
        let pending = self.question([.folder("/dd/Kite-abc"), .compilationCache], in: self.derivedData)
        #expect(pending.partsSubject == "the compilation cache and DerivedData for Kite")
        #expect(pending.partsPlural)
        #expect(pending.blockedPartNames == ["the compilation cache"])
        #expect(pending.kilobytes == 600)
        #expect(pending.xcodeName.isEmpty)
    }

    @Test
    func `past three, parts are counted by what the item's folders are called`() {
        let caches = self.question(
            [.compilationCache, .moduleCache, .other, .folder("/dd/Atlas-abc")],
            in: self.derivedData,
        )
        #expect(caches.partsSubject == "4 parts of DerivedData")
        #expect(caches.partsPlural)

        let folders = self.question(Set(self.builds.paths.map(ItemPart.folder)), in: self.builds)
        #expect(folders.partsSubject == "4 .build folders")
        #expect(folders.partsPlural)
        #expect(folders.kilobytes == 100)
    }

    @Test
    func `a question names the kept folders it takes, ticked or whole, with their repositories`() {
        let kept = [
            KeptFolder(path: "/code/E/.build", repository: "/code/E/.build/Tool", kilobytes: 50),
            KeptFolder(path: "/code/F/.build", repository: "/code/F/.build", kilobytes: 5),
        ]
        let builds = ItemResult(
            item: .swiftpmBuilds,
            paths: ["/code/A/.build", "/code/E/.build", "/code/F/.build"],
            kilobytes: 95,
            location: "~/code",
            folderKilobytes: ["/code/A/.build": 40, "/code/E/.build": 50, "/code/F/.build": 5],
            kept: kept,
        )
        let one = self.question([.folder("/code/A/.build"), .folder("/code/E/.build")], in: builds)
        #expect(one.kilobytes == 90)
        #expect(one.keptNote == "E/.build holds a git repository, Tool: its edits and commits go too.")
        #expect(CleanQuestion(one, moveToTrash: true).cautions == [one.keptNote])
        let both = self.question(Set(kept.map { .folder($0.path) }), in: builds)
        #expect(both.keptNote == "2 folders hold a git repository: their edits and commits go too.")
        #expect(self.question([.folder("/code/A/.build")], in: builds).keptNote.isEmpty)

        let whole = PendingClean(items: [.swiftpmBuilds], stage: .confirm, rows: [Item: ScanRow](measured: [builds]))
        #expect(whole.kilobytes == 95)
        #expect(CleanQuestion(whole, moveToTrash: true).cautions
            == ["2 folders hold a git repository: their edits and commits go too."])
    }

    @Test
    func `the rest of DerivedData, ticked or whole, is asked about with the kept folder in it`() {
        var found = self.derivedData
        let packages = "/dd/SourcePackages"
        found.kept = [KeptFolder(path: packages, repository: "\(packages)/checkouts/parser", kilobytes: 4)]
        let note = "The rest of DerivedData holds a git repository, checkouts/parser: its edits and commits go too."
        #expect(self.question([.other], in: found).keptNote == note)
        #expect(self.question([.moduleCache], in: found).keptNote.isEmpty)
        let rows = [Item: ScanRow](measured: [found])
        #expect(PendingClean(items: [.derivedData], stage: .confirm, rows: rows).keptNote == note)
    }

    @Test
    func `a question names every worktree whose commits it takes, wherever each one is`() {
        let kept = { (path: String, worktrees: [String]) in
            KeptFolder(path: path, repository: "\(path)/checkouts/parser", kilobytes: 1, worktrees: worktrees)
        }
        var projects = self.derivedData
        projects.kept = [kept("/dd/Atlas-abc", ["/w/Fix"]), kept("/dd/Kite-abc", ["/w/Again", "/w/Trial"])]
        let whole = { (results: [ItemResult]) in
            let rows = [Item: ScanRow](measured: results)
            return PendingClean(items: results.map(\.item), stage: .confirm, rows: rows) {
                $0.replacing("/w/", with: "~/")
            }.keptNote
        }
        #expect(self.question([.folder("/dd/Atlas-abc")], in: projects).keptNote
            == "DerivedData for Atlas has the commits of a git worktree, /w/Fix: they go too.")
        #expect(whole([projects])
            == "2 folders have the commits of git worktrees, ~/Fix, ~/Again and ~/Trial: they go too.")

        projects.kept = [kept("/dd/SourcePackages", ["/w/Fix"])]
        #expect(self.question([.other], in: projects).keptNote
            == "The rest of DerivedData has the commits of a git worktree, /w/Fix: they go too.")
        #expect(self.question([.moduleCache], in: projects).keptNote.isEmpty)

        let build = KeptFolder(path: "/code/F/.build", repository: "/code/F/.build", kilobytes: 5)
        let builds = ItemResult(item: .swiftpmBuilds, paths: [build.path], kilobytes: 5, location: "", kept: [build])
        projects.kept = [kept("/dd/Atlas-abc", [])]
        #expect(whole([projects, builds]) == "F/.build is a git repository: its edits and commits go too. "
            + "DerivedData for Atlas couldn't be read whole, and may have a git worktree's commits: they go too.")
    }

    @Test
    func `a question says when a cache may have the commits of more worktrees than it names`() {
        let ask = { (item: Item, kept: [KeptFolder]) in
            let result = ItemResult(item: item, paths: kept.map(\.path), kilobytes: 8, location: "", kept: kept)
            return PendingClean(items: [item], stage: .confirm, rows: [Item: ScanRow](measured: [result])).keptNote
        }
        let caches = ["Acme", "Orbit"].map { name in
            let path = "/caches/\(name)/SourcePackages"
            return KeptFolder(path: path, repository: path, kilobytes: 4, worktrees: ["/w/\(name)"], unread: [path])
        }
        #expect(ask(.sourcePackages, [caches[0]]) == "The package checkouts have the commits of a git worktree, "
            + "/w/Acme, and may have more, since they couldn't be read whole: they go too.")
        #expect(ask(.sourcePackages, caches)
            == "2 folders have the commits of git worktrees, /w/Acme and /w/Orbit: they go too. "
            + "2 folders couldn't be read whole, and may have a git worktree's commits: they go too.")
    }

    @Test
    func `a question calls the only package cache by its item's name, taken whole or ticked`() {
        let cache = { (item: Item, paths: [String]) in
            ItemResult(item: item, paths: paths, kilobytes: 8, location: "", kept: [
                KeptFolder(path: paths[0], repository: paths[0], kilobytes: 8, worktrees: ["/w/Fix"]),
            ])
        }
        let whole = { (result: ItemResult) in
            PendingClean(items: [result.item], stage: .confirm, rows: [Item: ScanRow](measured: [result]))
        }
        let swiftpm = cache(.swiftpmCache, ["/caches/org.swift.swiftpm"])
        let note = "The SwiftPM cache has the commits of a git worktree, /w/Fix: they go too."
        #expect(whole(swiftpm).keptNote == note)
        let ticked = self.question([.folder("/caches/org.swift.swiftpm")], in: swiftpm)
        #expect(ticked.keptNote == note)
        #expect(ticked.partsSubject == "the SwiftPM cache")

        #expect(whole(cache(.sourcePackages, ["/caches/Acme/SourcePackages"])).keptNote
            == "The package checkouts have the commits of a git worktree, /w/Fix: they go too.")
        let several = cache(.sourcePackages, ["/caches/Acme/SourcePackages", "/caches/Orbit/SourcePackages"])
        #expect(whole(several).keptNote
            == "Acme/SourcePackages has the commits of a git worktree, /w/Fix: they go too.")
    }

    @Test
    func `one project is the one to close, when Xcode is open and builds into it`() {
        let project = self.question([.folder("/dd/Atlas-abc")], in: self.derivedData, xcodeOpen: true)
        #expect(project.partsSubject == "DerivedData for Atlas")
        #expect(project.xcodeOpen)
        #expect(project.xcodeName == "Atlas")
        #expect(project.kilobytes == 300)

        let folder = self.question([.folder("/code/A/.build")], in: self.builds, xcodeOpen: true)
        #expect(folder.partsSubject == "A/.build")
        #expect(!folder.xcodeOpen)
    }

    @Test
    func `a development build adds its note to what deletes for good, and to nothing else`() {
        let rows = [Item: ScanRow](measured: [self.builds, ItemResult(.homebrew, kilobytes: 8)])
        let builds = PendingClean(items: [.swiftpmBuilds], stage: .confirm, rows: rows)
        let withBrew = PendingClean(items: [.swiftpmBuilds, .homebrew], stage: .confirm, rows: rows)
        let part = self.question([.folder("/code/A/.build")], in: self.builds)
        let asked: [(PendingClean, moveToTrash: Bool, adds: Bool)] = [
            (builds, false, true), (part, false, true), (withBrew, false, true), (withBrew, true, true),
            (builds, true, false), (part, true, false),
        ]
        for (pending, moveToTrash, adds) in asked {
            #expect(CleanQuestion(pending, moveToTrash: moveToTrash).takesForGood == adds)
        }
    }

    @Test
    func `without the scan's result, the question names nothing`() {
        let pending = CleanPrompt.partsQuestion(
            [.compilationCache],
            of: .derivedData,
            in: nil,
            xcodeOpen: true,
            stage: .confirm,
        )
        #expect(pending.parts == [.compilationCache])
        #expect(pending.partsSubject.isEmpty)
        #expect(pending.kilobytes == 0)
        #expect(!pending.xcodeOpen)
    }

    @Test
    func `the inspector's button names the parts with their size, and folders Xcode didn't make by count`() {
        let caches: Set<ItemPart> = [.compilationCache]
        let size = SizeText.of(kilobytes: 2048)
        let words = [(caches, 0), (caches, 2), ([], 1), ([], 3)].map { parts, folders in
            CleanPrompt.tickedSummary(parts, kilobytes: 2048, folders: folders, in: .derivedData)
        }
        #expect(words == ["1 part, \(size)", "1 part, \(size), and 2 folders", "1 folder", "3 folders"])
    }
}
