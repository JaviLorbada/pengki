import Testing
@testable import PengkiKit

/// A folder with another disk mounted in it stays whole: deleting it would
/// empty that disk too.
@Suite("Folders with another disk mounted in them")
struct MountedDisksTests {
    private let mac = FakeMac()
    private let mounts = FakeMounts()

    private func engine() throws -> Engine {
        var config = ScanConfig.fromEnvironment(self.mac.home.environment)
        config.environment = self.mac.home.environment
        return try Engine(config: config, dependencies: Dependencies(tools: self.mac.tools.tools, mounts: self.mounts))
    }

    /// Makes a package's Xcode build folder, and gives its resolved path.
    private func makeBuild(_ engine: Engine) -> String {
        self.mac.home.touch("\(self.mac.home.projects)/App/Package.swift")
        self.mac.home.fillXcodeBuild("\(self.mac.home.projects)/App/build")
        return "\(engine.policy.homeReal)/Workspace/App/build"
    }

    @Test
    func `the folder is found by its path, whatever the letter case, and not by one beside it or itself`() throws {
        let disks = MountedDisks(reader: FakeMounts("/Home/App/Build/Mnt/disk", "/home/App/build2/mnt", "/home/Web"))
        #expect(try disks.disks(in: "/home/App/build") == ["Mnt/disk"])
        #expect(try disks.disks(in: "/home/App/buil") == [])
        #expect(try disks.disks(in: "/home/Web") == [])
    }

    /// Swift takes a slash and a combining accent after it for one character.
    @Test
    func `the folder is found when the disk's name, or its own, starts with an accent`() throws {
        let disks = MountedDisks(reader: FakeMounts(
            "/home/App/build/\u{301}disk",
            "/home/\u{301}Web/build/mnt/\u{301}disk",
        ))
        #expect(try disks.disks(in: "/home/App/build") == ["\u{301}disk"])
        #expect(try disks.disks(in: "/home/\u{301}Web/build") == ["mnt/\u{301}disk"])
        #expect(try disks.disks(in: "/home/App/build/\u{301}disk") == [])
    }

    @Test(arguments: ["", "/System/Volumes/Data"], ["", "/System/Volumes/Data"])
    func `the folder is found whether its path and the disk's start at the root or at the data volume`(
        folder: String,
        disk: String,
    ) throws {
        let disks = MountedDisks(reader: FakeMounts("\(disk)/Users/me/App/build/mnt/disk", "/System/Volumes/Data"))
        #expect(try disks.disks(in: "\(folder)/Users/me/App/build") == ["mnt/disk"])
    }

    @Test
    func `macOS lists the disk this runs from`() throws {
        #expect(try SystemMountPoints().mountPoints().contains("/"))
    }

    @Test(arguments: [
        (Item.xcodeBuilds, "Workspace/App/build"),
        (.derivedData, FakeHome.derivedData),
        (.swiftpmCache, "Library/Caches/org.swift.swiftpm"),
    ])
    func `a scan leaves the folder out and says why`(item: Item, folder: String) async throws {
        let engine = try self.engine()
        _ = self.makeBuild(engine)
        self.mac.home.fill(self.mac.home.path("\(folder)/App"))
        let real = "\(engine.policy.homeReal)/\(folder)"
        #expect(await engine.scan().collected().result(item)?.paths == [real])

        self.mounts.mount(at: "\(real)/App/mnt")
        let events = await engine.scan().collected()
        #expect(events.result(item)?.paths == [])
        #expect(events.result(item)?.kilobytes == 0)
        #expect(events
            .warnings ==
            ["Skipped \(real): another disk is mounted in it, App/mnt. Eject the disk to clean this folder."])
    }

    @Test(arguments: [CleanMode.trash, .delete])
    func `a disk mounted since the scan keeps the folder whole, and so does not knowing`(mode: CleanMode) async throws {
        let engine = try self.engine()
        let build = self.makeBuild(engine)
        let result = try #require(await engine.scan().collected().result(.xcodeBuilds))

        self.mounts.mount(at: "\(build)/mnt")
        let mounted = await engine.clean(result, mode: mode)
        #expect(mounted.skipped == [build])
        #expect(mounted
            .warnings == ["Skipped \(build): another disk is mounted in it, mnt. Eject the disk to clean this folder."])

        self.mounts.fail()
        let unknown = await engine.clean(result, mode: mode)
        #expect(unknown.warnings == [
            "Skipped \(build): Pengki couldn't tell whether another disk is mounted in it.",
        ])
        #expect(self.mac.home.isFile("\(build)/App.build/file"))
    }

    @Test
    func `a worktree with a disk in it stays, and the report says so and gives no command to remove it`() async throws {
        let fixture = WorktreeFixture(self.mac.home)
        let path = fixture.add(self.mac.home.path(".tool/worktrees/clean"), branch: "clean")
        let engine = try self.engine()
        let before = try #require(await engine.extras().worktrees.first)
        #expect(before.wouldLose == nil)

        let real = try #require(FileSystem.physicalDirectory(path))
        self.mounts.mount(at: "\(real)/build/mnt")
        let after = try #require(await engine.extras().worktrees.first)
        #expect(after.wouldLose == "Another disk is mounted in it, build/mnt")
        let report = Report(style: .plain, command: .product)
            .extras(Extras(worktrees: [after]), staleDays: 90, policy: engine.policy)
        #expect(report.contains(
            "Another disk is mounted in it, build/mnt. The app can remove it once no disk is mounted in it.",
        ))
        #expect(!report.contains("Remove with:") && !report.contains("Trash"))
        #expect(await engine.loss(of: before) == WorktreeLoss(mountedDisks: ["build/mnt"]))
        #expect(await engine.removeWorktree(before) == .holdsMore(WorktreeLoss(mountedDisks: ["build/mnt"])))

        self.mounts.fail()
        let unknown = try #require(await engine.extras().worktrees.first)
        #expect(await engine.loss(of: before) == WorktreeLoss(mountedDisks: nil))
        #expect(unknown.wouldLose == "Couldn't check whether another disk is mounted in it")
        #expect(await engine.removeWorktree(before) == .holdsMore(WorktreeLoss(mountedDisks: nil)))
        #expect(self.mac.home.exists(path))
    }
}
