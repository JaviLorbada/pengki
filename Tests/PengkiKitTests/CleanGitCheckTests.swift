import Synchronization
import Testing
@testable import PengkiKit

/// A build folder can change between a scan and its clean: a repository
/// cloned into it, or files git starts to track. A clean asks git again
/// right before each folder goes. Run as devclean, it goes as the script's does.
@Suite("Asking git again before a clean")
struct CleanGitCheckTests {
    /// Two projects with a `node_modules` each, in a repository that ignores
    /// them, scanned before anything changes.
    private struct Scanned {
        let mac = FakeMac()
        let engine: Engine
        let result: ItemResult
        /// The folder the tests change after the scan.
        let changed: String
        let other: String

        init(
            command: CommandName = .product,
            repositoryInside: Bool = false,
            gitAnswer: (@Sendable (String, String) async -> String?)? = nil,
        ) async throws {
            let home = self.mac.home
            home.git(["init", "-q", home.projects])
            for project in ["Changed", "Other"] {
                home.touch("\(home.projects)/\(project)/package.json")
                home.fill("\(home.projects)/\(project)/node_modules/lib")
            }
            if repositoryInside {
                home.fill("\(home.projects)/Changed/node_modules/known/.git")
            }
            self.mac.tools.gitAnswer = gitAnswer
            var config = ScanConfig.fromEnvironment(home.environment, includeExtras: false, command: command)
            config.skipped.remove(.nodeModules)
            config.listsKeptFolders = command == .product
            self.engine = try Engine(config: config, tools: self.mac.tools.tools)
            self.result = try #require(await self.engine.scan().collected().result(.nodeModules))
            let projects = "\(self.engine.policy.homeReal)/Workspace"
            self.changed = "\(projects)/Changed/node_modules"
            self.other = "\(projects)/Other/node_modules"
            try #require(self.result.paths == [self.changed, self.other])
        }

        /// That only the other folder went, and why the changed one stayed.
        func expectChangedStays(_ outcome: CleanOutcome, because reason: String) {
            #expect(outcome.removed.map(\.original) == [self.other])
            #expect(outcome.skipped == [self.changed])
            #expect(outcome.failed.isEmpty)
            #expect(outcome.warnings == ["Skipped \(self.changed): \(reason)."])
            #expect(self.mac.home.exists(self.changed))
            #expect(!self.mac.home.exists(self.other))
        }
    }

    @Test(arguments: [CleanMode.trash, .delete])
    func `a folder that got a repository since the scan stays, and the others go`(_ mode: CleanMode) async throws {
        let scanned = try await Scanned()
        scanned.mac.home.fill("\(scanned.changed)/foo/.git")

        let outcome = await scanned.engine.clean(scanned.result, mode: mode)
        scanned.expectChangedStays(outcome, because: "it holds a git repository, foo")
    }

    @Test(arguments: [CleanMode.trash, .delete])
    func `a folder git tracks since the scan stays, and the others go`(_ mode: CleanMode) async throws {
        let scanned = try await Scanned()
        let home = scanned.mac.home
        home.git(["-C", home.projects, "add", "-f", "Changed/node_modules/lib"])

        let outcome = await scanned.engine.clean(scanned.result, mode: mode)
        scanned.expectChangedStays(outcome, because: "git tracks files in it")
    }

    @Test
    func `a folder git can't answer for any more stays`() async throws {
        let answers = Mutex(true)
        let scanned = try await Scanned { directory, _ in
            answers.withLock { $0 } || directory.hasSuffix("Other") ? "" : nil
        }
        answers.withLock { $0 = false }

        let outcome = await scanned.engine.clean(scanned.result, mode: .delete)
        scanned.expectChangedStays(outcome, because: "couldn't check whether git tracks it")
    }

    @Test
    func `a folder the scan said holds a repository goes, unless git tracks it since`() async throws {
        let scanned = try await Scanned(repositoryInside: true)
        #expect(scanned.result.kept?.map(\.path) == [scanned.changed])
        let outcome = await scanned.engine.clean(scanned.result, mode: .trash)
        #expect(outcome.removed.map(\.original) == scanned.result.paths)
        #expect(outcome.warnings.isEmpty)

        let tracked = try await Scanned(repositoryInside: true)
        let home = tracked.mac.home
        home.git(["-C", home.projects, "add", "-f", "Changed/node_modules/lib"])
        let kept = await tracked.engine.clean(tracked.result, mode: .trash)
        tracked.expectChangedStays(kept, because: "git tracks files in it")
    }

    @Test
    func `a folder cleaned on its own is asked about too, and doesn't count as cleaned`() async throws {
        let scanned = try await Scanned()
        scanned.mac.home.fill("\(scanned.changed)/.git")

        let parts: Set<ItemPart> = [.folder(scanned.changed), .folder(scanned.other)]
        let outcome = await scanned.engine.clean(parts, of: scanned.result, mode: .trash)
        scanned.expectChangedStays(outcome.outcome, because: "it is a git repository")
        #expect(outcome.cleaned == [.folder(scanned.other)])
    }

    @Test
    func `run as devclean, a clean asks git nothing and the folder goes`() async throws {
        let scanned = try await Scanned(command: .original)
        scanned.mac.home.fill("\(scanned.changed)/foo/.git")
        let calls = scanned.mac.tools.log.calls

        let outcome = await scanned.engine.clean(scanned.result, mode: .delete)
        #expect(outcome.removed.map(\.original) == scanned.result.paths)
        #expect(outcome.warnings.isEmpty)
        #expect(scanned.mac.tools.log.calls == calls)
    }
}
