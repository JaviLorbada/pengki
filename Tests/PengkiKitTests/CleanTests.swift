import Foundation
import System
import Testing
@testable import PengkiKit

@Suite("Cleaning")
struct CleanTests {
    private func scanned(_ item: Item, _ engine: Engine) async throws -> ItemResult {
        try #require(await engine.scan().collected().result(item))
    }

    @Test
    func `trash mode moves each folder to the Trash and Put back restores it`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/CocoaPods"))
        home.fill(home.path("Library/Caches/Sourcery"))
        let engine = try mac.engine()
        let result = try await scanned(.toolCaches, engine)

        let outcome = await engine.clean(result, mode: .trash)
        #expect(outcome.removed.count == 2)
        #expect(outcome.canPutBack)
        #expect(outcome.warnings.isEmpty)
        #expect(!home.exists(home.path("Library/Caches/CocoaPods")))
        for removed in outcome.removed {
            #expect(try home.exists(#require(removed.trashed)))
        }

        let putBack = await engine.putBack(outcome)
        #expect(putBack.failed.isEmpty)
        #expect(putBack.restored.count == 2)
        #expect(home.isFile(home.path("Library/Caches/CocoaPods/file")))
        #expect(home.isFile(home.path("Library/Caches/Sourcery/file")))
    }

    @Test
    func `Playwright MCP's browser profiles stay, and only the browsers go`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/ms-playwright/chromium-1243"))
        home.fill(home.path("Library/Caches/ms-playwright/ffmpeg-1011"))
        home.fill(home.path("Library/Caches/ms-playwright/mcp-chrome-profile"))
        let engine = try mac.engine()
        let result = try await scanned(.toolCaches, engine)
        let names = result.paths.map { URL(fileURLWithPath: $0).lastPathComponent }
        #expect(names.sorted() == ["chromium-1243", "ffmpeg-1011"])

        let outcome = await engine.clean(result, mode: .delete)
        #expect(outcome.removed.count == 2)
        #expect(home.isFile(home.path("Library/Caches/ms-playwright/mcp-chrome-profile/file")))
        #expect(!home.exists(home.path("Library/Caches/ms-playwright/chromium-1243")))
    }

    @Test
    func `browsers in a folder the Playwright one links to stay, as with any other linked cache`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Dev/playwright/chromium-1243"))
        home.fill(home.path("Dev/playwright/mcp-chrome-profile"))
        home.symlink(home.path("Dev/playwright"), at: home.path("Library/Caches/ms-playwright"))
        let result = try await scanned(.toolCaches, mac.engine())
        #expect(result.paths.isEmpty)
    }

    @Test
    func `without a Playwright MCP profile the whole Playwright folder goes, as the script's does`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/ms-playwright/chromium-1243"))
        let engine = try mac.engine()
        let result = try await scanned(.toolCaches, engine)
        #expect(result.paths.map { URL(fileURLWithPath: $0).lastPathComponent } == ["ms-playwright"])
    }

    @Test
    func `put back never replaces something that took the folder's place`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path(".npm/_cacache"))
        let engine = try mac.engine()
        let outcome = try await engine.clean(self.scanned(.npmCache, engine), mode: .trash)
        home.write(home.path(".npm/_cacache/new"), "new\n")

        let putBack = await engine.putBack(outcome)
        #expect(putBack.restored.isEmpty)
        #expect(putBack.failed == outcome.removed.map(\.original))
        #expect(putBack.replaced == putBack.failed)
        #expect(home.isFile(home.path(".npm/_cacache/new")))
        #expect(!home.exists(home.path(".npm/_cacache/file")))
    }

    /// With the whole Trash away, as on a disk that isn't there, it can't tell.
    @Test(arguments: [true, false])
    func `put back says what left the Trash only when it can look there`(isThere: Bool) async throws {
        let mac = FakeMac()
        mac.home.fill(mac.home.path(".npm/_cacache"))
        let engine = try mac.engine()
        let outcome = try await engine.clean(self.scanned(.npmCache, engine), mode: .trash)
        let trashed = try #require(outcome.removed.first?.trashed)
        try FileManager.default.removeItem(atPath: isThere ? trashed : mac.tools.trashFolder)

        let putBack = await engine.putBack(outcome)
        #expect(putBack.failed == outcome.removed.map(\.original))
        #expect(putBack.missing == (isThere ? putBack.failed : []))
    }

    @Test
    func `with the Trash behind a link, its disk away for a moment, nothing left it, and it can come back`(
    ) async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path(".npm/_cacache"))
        home.symlink(home.outside("disk"), at: mac.tools.trashFolder)
        try FileManager.default.createDirectory(atPath: home.outside("disk"), withIntermediateDirectories: true)
        let engine = try mac.engine()
        let outcome = try await engine.clean(self.scanned(.npmCache, engine), mode: .trash)
        let originals = outcome.removed.map(\.original)

        try FileManager.default.moveItem(atPath: home.outside("disk"), toPath: home.outside("away"))
        #expect(await engine.putBack(outcome) == PutBackOutcome(failed: originals))
        try FileManager.default.moveItem(atPath: home.outside("away"), toPath: home.outside("disk"))
        #expect(await engine.putBack(outcome) == PutBackOutcome(restored: originals))
        #expect(home.exists(home.path(".npm/_cacache/file")))
    }

    @Test
    func `measuring one item again finds what came back, and tells of nothing else`() async throws {
        let mac = FakeMac()
        mac.home.fill(mac.home.path(".npm/_cacache"))
        let engine = try mac.engine()
        let before = try await self.scanned(.npmCache, engine)
        _ = await engine.putBack(engine.clean(before, mode: .trash))

        let events = await engine.measure(.npmCache).collected()
        #expect(events.result(.npmCache) == before)
        #expect(events.allSatisfy { event in
            switch event {
            case .started(.npmCache),
                 .progress(.npmCache, _),
                 .finished:
                true
            default:
                false
            }
        })
    }

    /// Whether or not Pengki could tell, right after the move, which one it was.
    @Test(arguments: [true, false])
    func `put back leaves another folder that took its place in the Trash`(isKnown: Bool) async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path(".npm/_cacache"))
        let engine = try mac.engine()
        var outcome = try await engine.clean(self.scanned(.npmCache, engine), mode: .trash)
        // The Trash was emptied, and a folder with the same name went there.
        let trashed = try #require(outcome.removed.first?.trashed)
        if !isKnown {
            outcome.removed[0].trashedID = nil
        }
        try FileManager.default.removeItem(atPath: trashed)
        home.write("\(trashed)/theirs", "theirs\n")

        let putBack = await engine.putBack(outcome)
        #expect(putBack.restored.isEmpty)
        #expect(putBack.failed == outcome.removed.map(\.original))
        #expect(home.isFile("\(trashed)/theirs"))
    }

    /// Whether or not Pengki could tell, right after the move, which one it was.
    @Test(arguments: [true, false])
    func `with its place taken, put back says so only of a folder still in the Trash`(isKnown: Bool) async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path(".npm/_cacache"))
        let engine = try mac.engine()
        var outcome = try await engine.clean(self.scanned(.npmCache, engine), mode: .trash)
        // The folder was made again, and another one has its name in the Trash.
        let trashed = try #require(outcome.removed.first?.trashed)
        if !isKnown {
            outcome.removed[0].trashedID = nil
        }
        try FileManager.default.removeItem(atPath: trashed)
        home.write("\(trashed)/theirs", "theirs\n")
        home.write(home.path(".npm/_cacache/new"), "new\n")

        let putBack = await engine.putBack(outcome)
        #expect(putBack == PutBackOutcome(failed: outcome.removed.map(\.original)))
        #expect(home.isFile("\(trashed)/theirs"))
        #expect(home.isFile(home.path(".npm/_cacache/new")))
    }

    @Test
    func `put back refuses when the parent now leads outside home`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/CocoaPods"))
        let engine = try mac.engine()
        let outcome = try await engine.clean(self.scanned(.toolCaches, engine), mode: .trash)
        try FileManager.default.moveItem(atPath: home.path("Library/Caches"), toPath: home.outside("moved"))
        home.symlink(home.outside("moved"), at: home.path("Library/Caches"))

        let putBack = await engine.putBack(outcome)
        #expect(putBack.restored.isEmpty)
        #expect(!home.exists(home.outside("moved/CocoaPods")))
    }

    @Test
    func `trash mode rechecks each path like delete mode`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/org.swift.swiftpm"))
        let engine = try mac.engine()
        let result = try await scanned(.swiftpmCache, engine)
        try FileManager.default.moveItem(atPath: home.path("Library/Caches"), toPath: home.outside("moved"))
        home.symlink(home.outside("moved"), at: home.path("Library/Caches"))

        let outcome = await engine.clean(result, mode: .trash)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.skipped == result.paths)
        #expect(outcome.warnings.first?.contains("changed since the scan") == true)
        #expect(home.isFile(home.outside("moved/org.swift.swiftpm/file")))
        #expect(!mac.tools.log.calls.contains { $0.hasPrefix("trash") })
    }

    @Test
    func `simulators and Homebrew go through their tools in either mode, and failures warn`() async throws {
        let mac = FakeMac()
        mac.tools.simctl.deleteSucceeds = false
        mac.tools.brew.cleanupSucceeds = false
        let engine = try mac.engine()
        let simulators = ItemResult(item: .simulators, paths: [], kilobytes: 4, location: "")
        let homebrew = ItemResult(item: .homebrew, paths: [], kilobytes: 4, location: "")

        let first = await engine.clean(simulators, mode: .trash)
        #expect(first.toolSucceeded == false)
        #expect(first.warnings == ["Couldn't delete unavailable simulators."])
        #expect(!first.canPutBack)
        let second = await engine.clean(homebrew, mode: .delete)
        #expect(second.warnings == ["brew cleanup failed. Run it yourself to see why."])
        #expect(mac.tools.log.contains("xcrun simctl delete unavailable"))
        #expect(mac.tools.log.contains("brew cleanup --prune=all"))
    }

    @Test(arguments: [CommandName.product, .original])
    func `a folder that can't be checked isn't taken for gone, but the script stays quiet`(
        command: CommandName,
    ) async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path(".npm/_cacache"))
        let config = ScanConfig.fromEnvironment(home.environment, command: command)
        let engine = try Engine(config: config, dependencies: Dependencies(tools: mac.tools.tools))
        let result = try await scanned(.npmCache, engine)
        // Nothing in .npm can be looked at.
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: home.path(".npm"))
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: home.path(".npm")) }

        let outcome = await engine.clean(result, mode: .trash)
        #expect(outcome.failed == (command == .product ? result.paths : []))
        #expect(outcome.reasons == (command == .product ? [result.paths[0]: .permissionDenied] : [:]))
        #expect(outcome.foundNothing == (command == .original))
        #expect(outcome.warnings.count == outcome.failed.count)
    }

    @Test
    func `paths already gone are skipped quietly`() async throws {
        let mac = FakeMac()
        let engine = try mac.engine()
        let result = ItemResult(
            item: .npmCache,
            paths: [engine.policy.homeReal + "/.npm/_cacache"],
            kilobytes: 4,
            location: "",
        )
        let outcome = await engine.clean(result, mode: .delete)
        #expect(outcome.removed.isEmpty && outcome.skipped.isEmpty && outcome.warnings.isEmpty)
    }
}

@Suite("Command line session")
struct SessionTests {
    @Test
    func `the prompt deletes only on y, Y, yes or YES`() async {
        for (answer, deletes) in [
            ("y", true),
            ("YES", true),
            ("  yes  ", true),
            ("Yes", false),
            ("n", false),
            ("", false),
        ] {
            let mac = FakeMac()
            let home = mac.home
            home.fill(home.path("Library/Caches/org.swift.swiftpm"))
            let run = await mac.devclean("--run", input: [answer])
            #expect(run.status == 0)
            #expect(run.standardOutput.contains("Delete 4 KB? [y/N] "))
            #expect(home.exists(home.path("Library/Caches/org.swift.swiftpm")) != deletes, "answer \(answer)")
            #expect(run.output.contains("Nothing deleted.") != deletes)
        }
    }

    @Test
    func `closing input at the prompt deletes nothing`() async {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/org.swift.swiftpm"))
        let run = await mac.devclean("--run", input: [])
        #expect(run.status == 0)
        #expect(run.standardOutput.hasSuffix("Delete 4 KB? [y/N] Nothing deleted.\n"))
        #expect(home.exists(home.path("Library/Caches/org.swift.swiftpm")))
    }

    @Test
    func `pengki --run with no one to ask points to a terminal, not to a way past the question`() async {
        let mac = FakeMac()
        mac.home.fill(mac.home.path(FakeHome.derivedData))
        let run = await mac.pengki(["--run"])
        #expect(run.status == 1)
        #expect(run.standardError == "pengki: Not deleting: there is no one here to ask. "
            + "Run pengki --run in a terminal, where it asks first.\n")
        #expect(mac.home.isDirectory(mac.home.path(FakeHome.derivedData)))
    }

    @Test
    func `--run with nothing found says so without asking`() async {
        let mac = FakeMac()
        let run = await mac.devclean("--run", input: nil)
        #expect(run.status == 0)
        #expect(run.standardOutput.hasSuffix("\nNothing to clean.\n"))
        #expect(!run.output.contains("Also worth a look"))
    }

    @Test
    func `simulator running blocks --run too, unless the Xcode items are skipped`() async {
        let mac = FakeMac()
        let home = mac.home
        mac.tools.running = [.simulator]
        home.fill(home.path("Library/Caches/org.swift.swiftpm"))
        let blocked = await mac.devclean("--run", "--yes")
        #expect(blocked.status == 1)
        #expect(blocked.standardError == "devclean: Quit Simulator first, then run devclean --run again.\n")

        let allowed = await mac.devclean(
            "--run",
            "--yes",
            "--skip",
            "derived-data,simulators,device-installs,device-support",
        )
        #expect(allowed.status == 0)
        #expect(!home.exists(home.path("Library/Caches/org.swift.swiftpm")))
    }

    @Test
    func `report mode never asks about running apps`() async {
        let mac = FakeMac()
        mac.tools.running = [.xcode]
        let run = await mac.devclean()
        #expect(run.status == 0)
        #expect(!mac.tools.log.calls.contains { $0.hasPrefix("pgrep") })
    }

    @Test
    func `refuses to run as root or without a usable HOME`() async {
        let mac = FakeMac()
        let home = mac.home
        let root = await mac.devclean(effectiveUserID: 0)
        #expect(root.status == 1)
        #expect(root
            .standardError == "devclean: Don't run devclean with sudo. Everything it cleans belongs to your user.\n")
        let noHome = await mac.devclean(environment: ["HOME": home.path("missing")])
        #expect(noHome.status == 1)
        #expect(noHome.standardError == "devclean: HOME must be your home folder.\n")
        #expect(noHome.standardOutput.isEmpty)
    }

    @Test
    func `dim text only on a terminal, and never with NO_COLOR`() async {
        let mac = FakeMac()
        let home = mac.home
        let terminal = BufferTerminal(outputIsInteractive: true)
        _ = await CommandLineSession.run(
            CommandLineOptions(),
            environment: home.environment,
            tools: mac.tools.tools,
            terminal: terminal,
        )
        #expect(terminal.standardOutput.contains("\u{1B}[2m~/Library/Developer/Xcode/DerivedData\u{1B}[0m"))

        let plain = BufferTerminal(outputIsInteractive: true)
        var environment = home.environment
        environment["NO_COLOR"] = "1"
        _ = await CommandLineSession.run(
            CommandLineOptions(),
            environment: environment,
            tools: mac.tools.tools,
            terminal: plain,
        )
        #expect(!plain.standardOutput.contains("\u{1B}"))
    }

    @Test
    func `deleting prints each item, then the free space before and after`() async {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/org.swift.swiftpm"))
        home.fill(home.path("Library/Caches/CocoaPods"))
        let run = await mac.devclean("--run", "--yes")
        #expect(run.standardOutput.containsInOrder(
            "  Deleting SwiftPM package cache...\n", "  Deleting Tool caches (1)...\n", "\nDone. Free space: ", " -> ",
        ))
        #expect(!run.output.contains("Deleting Homebrew"))
    }

    @Test
    func `a folder that can't be deleted is left alone with its errno, and the warning says why`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let locked = home.fill(home.path("Library/Caches/CocoaPods/locked"))
        unsafe chmod(locked, 0o555)
        defer { unsafe chmod(locked, 0o755) }
        let engine = try mac.engine()
        let result = try #require(await engine.scan().collected().result(.toolCaches))

        let outcome = await engine.clean(result, mode: .delete)
        #expect(outcome.failed == result.paths)
        #expect(outcome.reasons == Dictionary(uniqueKeysWithValues: result.paths.map { ($0, .permissionDenied) }))
        #expect(outcome.warnings == result.paths.map {
            "Couldn't fully delete \(engine.policy.tilde($0)): some of it is read-only or belongs to another user"
        })
    }
}
