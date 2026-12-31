import Foundation
import Synchronization
import Testing
@testable import PengkiKit

@Suite("Path policy")
struct PathPolicyTests {
    @Test
    func `home is resolved once, and must be an absolute folder other than /`() throws {
        let home = FakeHome()
        let policy = try PathPolicy(home: home.home)
        #expect(policy.homeReal.hasPrefix("/private/var/") || !home.home.hasPrefix("/var/"))
        #expect(policy.homeReal == FileSystem.physicalDirectory(home.home))
        #expect(throws: PreflightError.badHome) { try PathPolicy(home: "/") }
        #expect(throws: PreflightError.badHome) { try PathPolicy(home: "") }
        #expect(throws: PreflightError.badHome) { try PathPolicy(home: "relative/home") }
        #expect(throws: PreflightError.badHome) { try PathPolicy(home: home.path("missing")) }
        home.touch(home.path("file"))
        #expect(throws: PreflightError.badHome) { try PathPolicy(home: home.path("file")) }
        #expect(throws: PreflightError.runningAsRoot) { try PathPolicy.preflight(home: home.home, effectiveUserID: 0) }
    }

    @Test
    func `only real folders strictly inside home pass`() throws {
        let home = FakeHome()
        let policy = try PathPolicy(home: home.home)
        home.fill(home.path("inside"))
        home.fill(home.outside("outside"))
        home.symlink(home.path("inside"), at: home.path("link-to-inside"))
        home.symlink(home.outside("outside"), at: home.path("link-to-outside"))
        home.touch(home.path("a-file"))

        #expect(policy.safePath(home.path("inside")) == "\(policy.homeReal)/inside")
        #expect(policy.safePath(home.home) == nil)
        #expect(policy.safePath(home.path(".")) == nil)
        #expect(policy.safePath(home.path("inside/..")) == nil)
        #expect(policy.safePath(home.path("../outside")) == nil)
        #expect(policy.safePath(home.outside("outside")) == nil)
        #expect(policy.safePath(home.path("link-to-inside")) == nil)
        #expect(policy.safePath(home.path("link-to-outside")) == nil)
        #expect(policy.safePath(home.path("link-to-outside/file")) == nil)
        #expect(policy.safePath(home.path("a-file")) == nil)
        #expect(policy.safePath(home.path("missing")) == nil)
    }

    @Test
    func `A sibling whose name starts with home's name is outside`() throws {
        let home = FakeHome()
        let policy = try PathPolicy(home: home.home)
        home.fill(home.outside("home2/cache"))
        #expect(policy.safePath(home.outside("home2/cache")) == nil)
        #expect(!policy.isStrictlyInsideHome("\(policy.homeReal)2/cache"))
        #expect(!policy.isStrictlyInsideHome("\(policy.homeReal)/"))
    }

    @Test
    func `A path is still safe only while it resolves to exactly itself`() throws {
        let home = FakeHome()
        let policy = try PathPolicy(home: home.home)
        home.fill(home.path("Library/Caches/thing"))
        let real = try #require(policy.safePath(home.path("Library/Caches/thing")))
        #expect(policy.stillSafe(real))

        try FileManager.default.moveItem(atPath: home.path("Library/Caches"), toPath: home.outside("moved"))
        home.symlink(home.outside("moved"), at: home.path("Library/Caches"))
        #expect(!policy.stillSafe(real))
    }

    @Test
    func `~ shortens and expands against HOME as given`() throws {
        let home = FakeHome()
        let policy = try PathPolicy(home: home.home)
        #expect(policy.tilde(home.home) == "~")
        #expect(policy.tilde(home.path("Library/Caches")) == "~/Library/Caches")
        #expect(policy.tilde("\(home.home)2/x") == "\(home.home)2/x")
        #expect(policy.tilde(policy.homeReal + "/x") == policy.homeReal + "/x")
        #expect(policy.expandTilde("~/Workspace") == home.path("Workspace"))
        #expect(policy.expandTilde("~") == home.home)
        #expect(policy.expandTilde("/a/~") == "/a/~")
    }

    @Test
    func `project folders are found, missing, or outside home`() throws {
        let home = FakeHome()
        let policy = try PathPolicy(home: home.home)
        home.mkdir(home.outside("elsewhere"))
        home.symlink(home.outside("elsewhere"), at: home.path("Code"))
        let folders = policy.projectFolders([home.projects, "~/Missing", home.path("Code"), "~", ""])
        #expect(folders.found == ["~/Workspace", "~"])
        #expect(folders.missing == ["~/Missing"])
        #expect(folders.outside == ["~/Code"])
        #expect(folders.roots == ["\(policy.homeReal)/Workspace", policy.homeReal])
    }
}

@Suite("Running tools")
struct ProcessRunnerTests {
    @Test
    func `tools are found through the environment's PATH and run in the C locale`() async throws {
        let runner = LiveProcessRunner(environment: ["PATH": "/nonexistent:/usr/bin:/bin", "LC_ALL": "es_ES.UTF-8"])
        #expect(runner.locate("env") == "/usr/bin/env")
        #expect(runner.locate("no-such-tool-anywhere") == nil)
        let output = try #require(await runner.run("env", []))
        #expect(output.succeeded)
        #expect(output.text.split(separator: "\n").contains("LC_ALL=C"))
    }

    @Test(arguments: [nil, "0"])
    func `brew keeps the dependencies nothing uses, whatever the environment says`(given: String?) async throws {
        var environment = ["PATH": "/usr/bin:/bin"]
        environment["HOMEBREW_NO_AUTOREMOVE"] = given
        #expect(try await self.autoremoveSetting(of: Tools.live(environment: environment)) == "1")
    }

    @Test(arguments: [nil, "0"])
    func `brew gets the environment as it is under the original script's name`(given: String?) async throws {
        var environment = ["PATH": "/usr/bin:/bin"]
        environment["HOMEBREW_NO_AUTOREMOVE"] = given
        let tools = Tools.live(environment: environment, command: .original)
        #expect(try await self.autoremoveSetting(of: tools) == given)
    }

    @Test
    func `the brew a scan stops is one the app waits for as it quits`() throws {
        let tools = Tools.live(environment: [:])
        let brew = try #require(tools.brew as? LiveBrewClient)
        let runner = try #require(brew.runner as? LiveProcessRunner)
        #expect(runner.stopping === tools.stopping)
    }

    @Test(.timeLimit(.minutes(5)))
    func `cancelling a run that stops when cancelled ends the tool and everything it started`() async throws {
        let home = FakeHome()
        let pids = home.path("pids")
        let script = self.childIgnoringTermScript(writingTo: pids, in: home)
        let runner = LiveProcessRunner(environment: [:])
        let run = Task {
            await runner.run("/bin/sh", ["-c", script], stopsWhenCancelled: true)
        }
        let started = try await self.processes(listedIn: pids)
        run.cancel()
        #expect(await run.value == nil)
        #expect(await self.ended(started))
    }

    /// The child is in a group of its own, so stopping the tool doesn't end
    /// it: a run that waited for the output would return only after it.
    @Test
    func `a cancelled run returns though a process it started still holds the output open`() async throws {
        let home = FakeHome()
        let pids = home.path("pids")
        let script = "set -m; /bin/sleep 300 & echo $$ $! > '\(pids)'; wait"
        let run = Task {
            await LiveProcessRunner(environment: [:]).run("/bin/sh", ["-c", script], stopsWhenCancelled: true)
        }
        let child = try #require(await self.processes(listedIn: pids).last)
        defer { kill(child, SIGKILL) }
        run.cancel()
        #expect(await run.value == nil)
        #expect(kill(child, 0) == 0, "it returned before the child ended")
    }

    @Test(.timeLimit(.minutes(5)), arguments: ["", ">/dev/null 2>&1"])
    func `the tools a runner stops have ended when its wait does, forced once the grace has passed`(
        childOutput: String,
    ) async throws {
        let home = FakeHome()
        let pids = home.path("pids")
        let script = self.childIgnoringTermScript(writingTo: pids, in: home, childOutput: childOutput)
        let runner = LiveProcessRunner(environment: [:])
        let run = Task {
            await runner.run("/bin/sh", ["-c", script], stopsWhenCancelled: true)
        }
        let started = try await self.processes(listedIn: pids)
        let cancelled = ContinuousClock.now
        run.cancel()
        await runner.stopping.ended()
        #expect(
            ContinuousClock.now - cancelled >= .seconds(1),
            "the child ignoring SIGTERM keeps it waiting for SIGKILL",
        )
        #expect(await self.ended(started))
    }

    /// A wait that sits the grace out never takes less than its second. One
    /// that doesn't can still take more while other tests run, so it gets a
    /// few tries.
    @Test(.timeLimit(.minutes(5)), arguments: ["", ">/dev/null 2>&1"])
    func `tools that end when asked end the wait at once`(childOutput: String) async throws {
        let grace = Duration.seconds(1)
        var shortest = grace
        for _ in 0..<30 where shortest >= grace {
            let home = FakeHome()
            let pids = home.path("pids")
            let script = "/bin/sleep 300 \(childOutput) & echo $$ $! > '\(pids)'; wait"
            let runner = LiveProcessRunner(environment: [:])
            let run = Task {
                await runner.run("/bin/sh", ["-c", script], stopsWhenCancelled: true)
            }
            let started = try await self.processes(listedIn: pids)
            let cancelled = ContinuousClock.now
            run.cancel()
            await runner.stopping.ended()
            shortest = min(shortest, ContinuousClock.now - cancelled)
            #expect(await self.ended(started))
        }
        #expect(shortest < grace)
    }

    @Test(.timeLimit(.minutes(5)))
    func `a tool stopped before its process group is known still keeps the wait until it has ended`() async throws {
        let home = FakeHome()
        let pids = home.path("pids")
        let script = self.childIgnoringTermScript(writingTo: pids, in: home)
        let stopping = StoppingTools()
        let launch = DispatchSemaphore(value: 0)
        let child = ChildProcess(
            executable: "/bin/sh",
            arguments: ["-c", script],
            environment: [:],
            input: nil,
            passthrough: false,
            stopping: stopping,
            started: { launch.wait() },
        )
        let run = Task {
            await child.run()
        }
        let started = try await self.processes(listedIn: pids)
        child.stop()
        let waiting = Task {
            await stopping.ended()
        }
        // Long enough for a wait that ignores the stop to have ended already.
        try await Task.sleep(for: .milliseconds(300))
        let released = ContinuousClock.now
        launch.signal()
        #expect(await run.value == nil)
        await waiting.value
        #expect(
            ContinuousClock.now - released >= .seconds(1),
            "the wait lasts until SIGKILL ends the child ignoring SIGTERM",
        )
        #expect(await self.ended(started))
    }

    @Test
    func `every tool a scan runs stops when the scan is cancelled, and nothing a clean runs does`() async {
        let runner = RecordingRunner(output: "")
        let simctl = LiveSimctlClient(runner: runner)
        let brew = LiveBrewClient(runner: runner)
        let git = LiveGitClient(runner: runner)
        _ = await simctl.unavailableDevicesListing()
        _ = await simctl.runtimesJSON()
        _ = await simctl.devicesJSON(in: .testing)
        _ = await brew.cleanupDryRun()
        _ = await LiveXcodeDefaults(runner: runner).customDerivedDataLocation()
        _ = await LiveXcodeSelect(runner: runner).selectedDeveloperDirectory()
        _ = await git.trackedFiles(in: "/Atlas", named: ".build", ignoring: [])
        _ = await git.worktreeList(in: "/Atlas")
        _ = await git.status(in: "/Atlas")
        _ = await git.refsContainingHead(in: "/Atlas")
        _ = await git.headCommitTime(in: "/Atlas")
        let scanned = runner.calls

        _ = await simctl.deleteUnavailable()
        _ = await simctl.deleteRuntime("Atlas-Runtime")
        _ = await simctl.perform(.erase, on: UUID(), in: .default)
        _ = await brew.cleanup()
        _ = await git.removeWorktree("/Atlas-feature", from: "/Atlas")

        #expect(scanned.count == 11)
        #expect(runner.stoppableCalls == scanned)
    }

    @Test
    func `cancelling any other run lets it finish`() async {
        let runner = LiveProcessRunner(environment: [:])
        let run = Task {
            await runner.run("/bin/sh", ["-c", "/bin/sleep 0.2; echo done"])
        }
        run.cancel()
        #expect(await run.value?.text == "done")
    }

    @Test
    func `A tool that isn't installed is reported, not run`() async {
        let runner = LiveProcessRunner(environment: ["PATH": "/nonexistent"])
        #expect(await runner.run("xcrun", []) == nil)
        #expect(!LiveSimctlClient(runner: runner).isAvailable)
        #expect(!LiveBrewClient(runner: runner).isAvailable)
        #expect(await LiveSimctlClient(runner: runner).deleteUnavailable() == false)
    }

    /// What a tool started as `tools` starts brew finds in
    /// `HOMEBREW_NO_AUTOREMOVE`, nil when it isn't set.
    private func autoremoveSetting(of tools: Tools) async throws -> String? {
        let brew = try #require(tools.brew as? LiveBrewClient)
        let output = try #require(await brew.runner.run("env", []))
        return output.text
            .split(separator: "\n")
            .first { $0.hasPrefix("HOMEBREW_NO_AUTOREMOVE=") }
            .map { String($0.drop { $0 != "=" }.dropFirst()) }
    }

    /// A script whose child ignores SIGTERM and holds the output open, as git
    /// can under brew, unless `childOutput` sends its own elsewhere. It writes
    /// its two process ids to `pids` only once the child ignores SIGTERM, so a
    /// test can't stop it before then.
    private func childIgnoringTermScript(
        writingTo pids: String,
        in home: FakeHome,
        childOutput: String = "",
    ) -> String {
        let ready = home.path("ready")
        return "(trap '' TERM; : > '\(ready)'; exec /bin/sleep 300 \(childOutput)) & "
            + "until [ -e '\(ready)' ]; do /bin/sleep 0.01; done; echo $$ $! > '\(pids)'; wait"
    }

    /// The two process ids the script writes to `path`, once it has.
    private func processes(listedIn path: String) async throws -> [pid_t] {
        for _ in 0..<6000 {
            let text = (try? String(contentsOfFile: path, encoding: .utf8)) ?? ""
            let ids = text.split(whereSeparator: \.isWhitespace).compactMap { pid_t($0) }
            if ids.count == 2 {
                return ids
            }
            try await Task.sleep(for: .milliseconds(10))
        }
        Issue.record("the script never wrote its process ids")
        return []
    }

    /// Whether every one of `ids` is gone within a minute or so.
    private func ended(_ ids: [pid_t]) async -> Bool {
        for _ in 0..<6000 {
            if ids.allSatisfy({ kill($0, 0) != 0 }) {
                return true
            }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return false
    }
}

@Suite("Measuring")
struct MeasuringTests {
    private func du(_ path: String) -> Int64 {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/du")
        process.arguments = ["-sk", path]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        process.start()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return Int64(output.split(separator: "\t").first ?? "0") ?? 0
    }

    @Test
    func `sizes match du -sk, counting hard links once and never following symlinks`() {
        let home = FakeHome()
        let tree = home.path("tree")
        home.fill("\(tree)/a/b/c")
        home.writeZeros("\(tree)/big", kilobytes: 1500)
        home.writeZeros("\(tree)/a/odd", kilobytes: 3)
        unsafe link("\(tree)/big", "\(tree)/a/hardlink")
        home.writeZeros(home.outside("elsewhere/huge"), kilobytes: 5000)
        home.symlink(home.outside("elsewhere"), at: "\(tree)/a/link")
        home.symlink("missing", at: "\(tree)/broken")

        let measured = SizeMeasurer(progressInterval: 2).measure(tree)
        #expect(measured.kilobytes == self.du(tree))
        #expect(measured.readable)
        #expect(SizeMeasurer().measure("\(tree)/a/link").kilobytes == self.du("\(tree)/a/link"))
        #expect(SizeMeasurer().measure(home.path("missing")).kilobytes == 0)
    }

    @Test
    func `progress reports a running total that ends at the size`() {
        let home = FakeHome()
        for n in 0..<20 {
            home.writeZeros(home.path("tree/f\(n)"), kilobytes: 8)
        }
        let totals = Mutex<[Int64]>([])
        let measured = SizeMeasurer(progressInterval: 5).measure(home.path("tree")) { bytes in
            totals.withLock { $0.append(bytes) }
        }
        let reported = totals.withLock { $0 }
        #expect(reported.count >= 4)
        #expect(reported == reported.sorted())
        #expect(reported.last == measured.kilobytes * 1024)
    }

    @Test
    func `free space matches df -k`() throws {
        let home = FakeHome()
        let space = try #require(DiskSpace.of(home.home))
        #expect(space.availableKilobytes > 0)
        #expect(space.totalKilobytes >= space.availableKilobytes)
        #expect(DiskSpace.of(home.path("missing")) == nil)
    }

    @Test
    func `macOS's available figure is read only when asked for, so the report stays df's`() throws {
        let home = FakeHome()
        #expect(try #require(DiskSpace.of(home.home)).availableIncludingPurgeableKilobytes == nil)
        let space = try #require(DiskSpace.of(home.home, includingPurgeable: true))
        if let available = space.availableIncludingPurgeableKilobytes {
            #expect(available > 0 && available <= space.totalKilobytes)
        }
    }
}
