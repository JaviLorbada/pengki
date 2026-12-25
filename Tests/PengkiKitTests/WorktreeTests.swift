import Foundation
import Testing
@testable import PengkiKit

/// A repository in the fake home's project folder, with worktrees in every
/// state git can leave one in, made with the real git.
struct WorktreeFixture {
    let home: FakeHome
    let repository: String
    /// When git takes it to be, as its dates are written; now if nil.
    let date: String?

    /// The repository at `repository`, or at `App` in the project folder.
    init(_ home: FakeHome, at repository: String? = nil, date: String? = nil) {
        self.home = home
        self.date = date
        self.repository = repository ?? "\(home.projects)/App"
        home.write("\(self.repository)/.gitignore", "build/\n.build/\nnode_modules/\ndist/\n.astro/\n.env\n.DS_Store\n")
        home.write("\(self.repository)/README", "App\n")
        self.git(["-C", self.repository, "init", "-q", "-b", "main"])
        self.git(["-C", self.repository, "add", ".gitignore", "README"])
        self.commit(in: self.repository, "First")
    }

    /// Runs git as the fake home's user, with a fixed identity and no
    /// signing, so the machine's own git settings don't matter.
    func git(_ arguments: [String]) {
        self.home.git(
            ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false"] + arguments,
            environment: self.home.environment.merging(self.date.map { ["GIT_COMMITTER_DATE": $0] } ?? [:]) { $1 },
        )
    }

    func commit(in folder: String, _ message: String) {
        self.git(["-C", folder, "commit", "-q", "--allow-empty", "-m", message])
    }

    /// `git worktree add`, with a new branch or detached.
    @discardableResult
    func add(_ path: String, branch: String?) -> String {
        self
            .git(
                ["-C", self.repository, "worktree", "add", "-q"] + (branch.map { ["-b", $0] } ?? ["--detach"]) +
                    [path],
            )
        return path
    }
}

@Suite("Git worktrees")
struct WorktreeTests {
    @Test
    func `worktrees are found through git wherever they live, with what would be lost`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        // Kept by a tool in a hidden folder of its own, outside the project folder.
        let clean = fixture.add(home.path(".tool/worktrees/clean"), branch: "clean")
        home.fill("\(clean)/build/output")
        let changed = fixture.add("\(fixture.repository)/.tool/worktrees/changed", branch: "changed")
        home.write("\(changed)/notes.txt", "draft\n")
        let detached = fixture.add(home.path(".tool/worktrees/detached"), branch: nil)
        fixture.commit(in: detached, "Only here")
        fixture.add(home.path(".tool/worktrees/detached-at-main"), branch: nil)
        let locked = fixture.add(home.path(".tool/worktrees/locked"), branch: "locked")
        fixture.git(["-C", fixture.repository, "worktree", "lock", locked])

        let worktrees = try await mac.engine().extras().worktrees
        let byName = Dictionary(uniqueKeysWithValues: worktrees.map { ($0.name, $0) })
        #expect(Set(byName.keys) == ["clean", "changed", "detached", "detached-at-main", "locked"])
        #expect(worktrees.allSatisfy { FileSystem.basename($0.repository) == "App" })

        let cleanOne = try #require(byName["clean"])
        #expect(cleanOne.branch == "clean" && cleanOne.changes == 0 && cleanOne.keptBecause == nil)
        #expect(cleanOne.kilobytes > 0 && cleanOne.lastCommit != nil)
        // The ignored build folder isn't a change; the untracked notes are.
        #expect(byName["changed"]?.keptBecause == "1 change not committed")
        #expect(byName["detached"]?.branch == nil)
        #expect(byName["detached"]?.keptBecause == "Commits on no branch")
        // Detached at a commit main holds: nothing to lose.
        #expect(byName["detached-at-main"]?.keptBecause == nil)
        #expect(byName["locked"]?.keptBecause == "Locked")
        // The repository's own working copy is never listed as one.
        #expect(byName["App"] == nil)
    }

    @Test
    func `under the original script's name no worktrees are listed and git isn't asked`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        fixture.add(home.path(".tool/worktrees/clean"), branch: "clean")
        var config = ScanConfig.fromEnvironment(home.environment, command: .original)
        config.environment = home.environment
        #expect(!config.includeWorktrees)
        let extras = try await Engine(config: config, tools: mac.tools.tools).extras()
        #expect(extras.worktrees.isEmpty)
        #expect(!mac.tools.log.calls.contains { $0.contains("worktree") })
    }

    @Test
    func `removing a worktree with nothing to lose runs git's own command and keeps its branch`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        let clean = fixture.add(home.path(".tool/worktrees/clean"), branch: "clean")
        home.fill("\(clean)/build/output")
        let engine = try mac.engine()
        let worktree = try #require(await engine.extras().worktrees.first)

        #expect(await engine.removeWorktree(worktree))
        #expect(!home.exists(clean))
        // With the path as git lists it, which may resolve symlinks HOME goes through.
        #expect(mac.tools.log.calls.contains {
            $0.hasPrefix("git -C \(worktree.repository) worktree remove /") && $0.hasSuffix("/.tool/worktrees/clean")
        })
        #expect(home.exists("\(fixture.repository)/.git/refs/heads/clean"))
        #expect(await engine.extras().worktrees.isEmpty)
    }

    @Test
    func `a worktree with changes, commits on no branch or a lock stays, and git is never asked`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        let changed = fixture.add(home.path(".tool/worktrees/changed"), branch: "changed")
        home.write("\(changed)/notes.txt", "draft\n")
        let detached = fixture.add(home.path(".tool/worktrees/detached"), branch: nil)
        fixture.commit(in: detached, "Only here")
        let locked = fixture.add(home.path(".tool/worktrees/locked"), branch: "locked")
        fixture.git(["-C", fixture.repository, "worktree", "lock", locked])
        let engine = try mac.engine()

        let worktrees = await engine.extras().worktrees
        #expect(worktrees.count == 3)
        for worktree in worktrees {
            #expect(await !engine.removeWorktree(worktree), "\(worktree.name)")
            #expect(home.exists(worktree.path))
        }
        #expect(!mac.tools.log.calls.contains { $0.contains("worktree remove") })
    }

    @Test
    func `a worktree that changed since it was listed is checked again, and kept`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        let clean = fixture.add(home.path(".tool/worktrees/clean"), branch: "clean")
        let engine = try mac.engine()
        let worktree = try #require(await engine.extras().worktrees.first)
        #expect(worktree.keptBecause == nil)

        home.write("\(clean)/notes.txt", "draft\n")
        #expect(await !engine.removeWorktree(worktree))
        #expect(home.exists(clean))
        // Nor a folder git doesn't list as one of the repository's worktrees.
        var stranger = worktree
        stranger.path = home.fill(home.path("Workspace/Other"))
        #expect(await !engine.removeWorktree(stranger))
        #expect(home.exists(stranger.path))
    }

    @Test
    func `worktrees outside the home folder aren't listed`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        fixture.add(home.outside("elsewhere"), branch: "elsewhere")
        #expect(try await mac.engine().extras().worktrees.isEmpty)
    }

    @Test
    func `a project folder of worktrees leads to their repository, wherever it is`() async throws {
        let mac = FakeMac()
        let home = mac.home
        // Only the folder a tool keeps its worktrees in is a project folder.
        let fixture = WorktreeFixture(home, at: home.path("Elsewhere/Tool"))
        fixture.add(home.path(".tool/worktrees/ab12/Tool"), branch: nil)
        fixture.add(home.path(".tool/worktrees/cd34/Tool"), branch: "fix")
        let engine = try mac.engine(projects: [home.path(".tool/worktrees")])

        let worktrees = await engine.extras().worktrees
        #expect(Set(worktrees.map(\.name)) == ["ab12/Tool", "cd34/Tool"])
        #expect(worktrees.allSatisfy { engine.policy.tilde($0.repository) == "~/Elsewhere/Tool" })
        // Git is asked of the repository, once, not of each worktree.
        #expect(mac.tools.log.calls.count(where: { $0.hasSuffix(" worktree list --porcelain") }) == 1)
    }

    @Test
    func `a repository found in a project folder and through its worktrees is asked once`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        fixture.add(home.path(".tool/worktrees/one"), branch: "one")
        fixture.add(home.path(".tool/worktrees/two"), branch: "two")
        let engine = try mac.engine(projects: [home.projects, home.path(".tool/worktrees")])

        #expect(await engine.extras().worktrees.map(\.name).sorted() == ["one", "two"])
        #expect(mac.tools.log.calls.count(where: { $0.hasSuffix(" worktree list --porcelain") }) == 1)
    }

    @Test
    func `worktrees of a bare repository lead back to it`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home, at: home.path("Elsewhere/Source"))
        let bare = home.path("Elsewhere/App.git")
        fixture.git(["clone", "-q", "--bare", fixture.repository, bare])
        fixture.git(["-C", bare, "worktree", "add", "-q", "-b", "feature", home.path(".tool/worktrees/feature")])
        let engine = try mac.engine(projects: [home.path(".tool/worktrees")])

        let worktree = try #require(await engine.extras().worktrees.first)
        #expect(worktree.name == "feature" && worktree.branch == "feature")
        #expect(engine.policy.tilde(worktree.repository) == "~/Elsewhere/App.git")
    }

    @Test
    func `a worktree whose repository is outside the home folder isn't listed`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home, at: home.outside("Outside/App"))
        fixture.add(home.path(".tool/worktrees/away"), branch: "away")

        #expect(try await mac.engine(projects: [home.path(".tool/worktrees")]).extras().worktrees.isEmpty)
        #expect(!mac.tools.log.calls.contains { $0.contains(" worktree list") })
    }

    @Test
    func `only a worktree's .git file leads to a repository`() throws {
        let home = FakeHome()
        // A relative gitdir, as git writes one with worktree.useRelativePaths.
        home.mkdir(home.path("Repo/.git/worktrees/w"))
        home.write(home.path("Repo/.git/worktrees/w/commondir"), "../..\n")
        home.write(home.path("w/.git"), "gitdir: ../Repo/.git/worktrees/w\n")
        let repository = try #require(FileSystem.physicalDirectory(home.path("Repo")))
        #expect(WorktreeScanner().repository(ofWorktree: home.path("w")) == repository)
        // A submodule's names a folder under modules.
        home.mkdir(home.path("Repo/.git/modules/lib"))
        home.write(home.path("Repo/lib/.git"), "gitdir: ../.git/modules/lib\n")
        #expect(WorktreeScanner().repository(ofWorktree: home.path("Repo/lib")) == nil)
        // A worktree whose repository is gone leads nowhere.
        home.write(home.path("orphan/.git"), "gitdir: \(home.path("Gone/.git/worktrees/orphan"))\n")
        #expect(WorktreeScanner().repository(ofWorktree: home.path("orphan")) == nil)
    }

    @Test
    func `git's porcelain listing gives the linked worktrees in order, without the main working copy`() {
        let listing = """
        worktree /r/App
        HEAD 1111
        branch refs/heads/main

        worktree /r/wt/one
        HEAD 2222
        branch refs/heads/feature/one
        locked reason here

        worktree /r/wt/two
        HEAD 3333
        detached

        worktree /r/wt/gone
        HEAD 4444
        detached
        prunable gitdir file points to non-existent location

        """
        #expect(GitWorktreeList(listing).linkedWorktrees == [
            .init(path: "/r/wt/one", branch: "feature/one", isLocked: true),
            .init(path: "/r/wt/two", branch: nil),
            .init(path: "/r/wt/gone", branch: nil, isPrunable: true),
        ])
    }

    @Test
    func `pengki's report lists worktrees with the command to remove them, and devclean's doesn't`() throws {
        let home = FakeHome()
        let policy = try PathPolicy(home: home.home)
        func worktree(_ name: String, changes: Int) -> GitWorktree {
            GitWorktree(
                path: home.path("Workspace/App/.tool/worktrees/\(name)"),
                repository: home.path("Workspace/App"),
                branch: name,
                kilobytes: 2048,
                lastCommit: Date(timeIntervalSince1970: 1_792_000_000),
                changes: changes,
                ignoredFiles: [],
                commitsKept: true,
                isLocked: false,
            )
        }
        let extras = Extras(worktrees: [worktree("clean", changes: 0), worktree("busy", changes: 3)])
        let report = Report(style: .plain, command: .product).extras(extras, staleDays: 90, policy: policy)
        #expect(report.contains("Git worktrees\n"))
        #expect(report.contains("App, branch clean, last commit 2026-10-14"))
        #expect(report.contains(
            "Nothing to lose. Remove with: git -C ~/Workspace/App worktree remove "
                + "~/Workspace/App/.tool/worktrees/clean",
        ))
        #expect(report.contains("3 changes not committed, so it stays."))
        let script = Report(style: .plain, command: .original).extras(extras, staleDays: 90, policy: policy)
        #expect(!script.contains("worktree"))
    }

    @Test
    func `a scan saved before worktrees were listed reads with none`() throws {
        let json = Data(#"{"xcodes":[],"runtimes":[]}"#.utf8)
        #expect(try JSONDecoder().decode(Extras.self, from: json).worktrees.isEmpty)
    }
}

/// How a worktree reads: its name, and the paths in the command that removes it.
extension WorktreeTests {
    @Test
    func `a worktree named like its repository is told apart by its parent folder`() {
        func named(_ path: String) -> String {
            GitWorktree(
                path: path,
                repository: "/h/Workspace/App",
                branch: nil,
                kilobytes: 0,
                lastCommit: nil,
                changes: 0,
                ignoredFiles: [],
                commitsKept: true,
                isLocked: false,
            ).name
        }
        #expect(named("/h/.tool/worktrees/fix-login/App") == "fix-login/App")
        #expect(named("/h/Workspace/App/.tool/worktrees/fix-login") == "fix-login")
    }

    @Test
    func `a path the shell would change is quoted in the command`() throws {
        let home = FakeHome()
        let policy = try PathPolicy(home: home.home)
        #expect(ShellWord.path(home.path("Work/App"), policy: policy) == "~/Work/App")
        #expect(ShellWord.path(home.path("My Work/App"), policy: policy) == "'\(home.home)/My Work/App'")
        #expect(ShellWord.quoted("it's") == #"'it'\''s'"#)
        // A joiner or an accent after a quote makes one character with it.
        #expect(ShellWord.quoted("'\u{200D} '\u{301}") == "''\\''\u{200D} '\\''\u{301}'")
    }
}

/// The files git ignores, which `git worktree remove` deletes with the worktree.
extension WorktreeTests {
    @Test
    func `a worktree holding a file git ignores that isn't build output stays, and git is never asked`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        let secrets = fixture.add(home.path(".tool/worktrees/secrets"), branch: "secrets")
        home.write("\(secrets)/.env", "TOKEN=1\n")
        home.fill("\(secrets)/node_modules/kit/index.js")
        let engine = try mac.engine()

        let worktree = try #require(await engine.extras().worktrees.first)
        #expect(worktree.changes == 0 && worktree.ignoredFiles == [".env"])
        #expect(worktree.keptBecause == "Holds .env, which git ignores")
        #expect(await !engine.removeWorktree(worktree))
        #expect(home.exists("\(secrets)/.env"))
        #expect(!mac.tools.log.calls.contains { $0.contains("worktree remove") })
    }

    @Test
    func `build output, dependencies and Finder's .DS_Store files git ignores don't keep a worktree`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        let built = fixture.add(home.path(".tool/worktrees/built"), branch: "built")
        home.fill("\(built)/build/output")
        home.fill("\(built)/node_modules/kit/index.js")
        home.fill("\(built)/Packages/Kit/.build/debug/Kit")
        // A bundler's output, and the types Astro generates.
        home.fill("\(built)/site/dist/index.html")
        home.fill("\(built)/site/.astro/types.d.ts")
        home.write("\(built)/.DS_Store", "")
        home.write("\(built)/Sources/.DS_Store", "")
        let engine = try mac.engine()

        let worktree = try #require(await engine.extras().worktrees.first)
        #expect(worktree.ignoredFiles == [] && worktree.keptBecause == nil)
        #expect(await engine.removeWorktree(worktree))
        #expect(!home.exists(built))
    }

    @Test
    func `git's status gives the changes and the files git ignores, leaving out build output and .DS_Store`() {
        let status = GitStatus(
            [
                "R  new name.swift", "old name.swift", "?? notes.txt",
                "!! .env", "!! .idea/", "!! docs/run.log", "!! build",
                "!! build/", "!! .build/", "!! Packages/Kit/.build/", "!! web/node_modules/", "!! target/debug.log",
                "!! .DS_Store", "!! Sources/.DS_Store", "!! .DS_Store.bak", "!! dist/", "!! site/.astro/", "",
            ].joined(separator: "\0"),
        )
        #expect(status.changes == 2)
        // A file called like a build folder isn't one.
        #expect(status.ignoredFiles == [".env", ".idea/", "docs/run.log", "build", ".DS_Store.bak"])
        #expect(!status.losesNothing)
        #expect(GitStatus("!! \u{301}notes\0").ignoredFiles == ["\u{301}notes"])
        #expect(GitStatus("!! node_modules/\0").losesNothing)
        #expect(GitStatus("").losesNothing)
    }

    @Test
    func `a Swift package's .swiftpm folder git ignores leaves nothing behind, but a file called .swiftpm counts`() {
        // As git lists the folder, or what a package's own .gitignore names inside it.
        #expect(GitStatus("!! .swiftpm/\0!! Kit/.swiftpm/xcode/xcuserdata/\0").losesNothing)
        // A file named like the folder, and a file beside the folder.
        #expect(GitStatus("!! .swiftpm\0!! Kit/.swiftpm/\0!! Kit/.netrc\0").ignoredFiles == [".swiftpm", "Kit/.netrc"])
    }

    @Test
    func `a worktree and pengki's report name the files git ignores that keep it, the first two by name`() throws {
        let home = FakeHome()
        let policy = try PathPolicy(home: home.home)
        func worktree(_ ignored: [String]) -> GitWorktree {
            GitWorktree(
                path: home.path(".tool/worktrees/fix"),
                repository: home.path("Workspace/App"),
                branch: "fix",
                kilobytes: 2048,
                lastCommit: nil,
                changes: 0,
                ignoredFiles: ignored,
                commitsKept: true,
                isLocked: false,
            )
        }
        #expect(worktree([]).keptBecause == nil)
        #expect(worktree([".env"]).keptBecause == "Holds .env, which git ignores")
        #expect(worktree([".env", ".idea/"]).keptBecause == "Holds .env and .idea/, which git ignores")
        #expect(worktree([".env", ".idea/", "notes.md"]).keptBecause == "Holds .env and 2 more that git ignores")
        let extras = Extras(worktrees: [worktree([".env"])])
        let report = Report(style: .plain, command: .product).extras(extras, staleDays: 90, policy: policy)
        #expect(report.contains("Holds .env, which git ignores, so it stays."))
    }
}

/// Paths as git gives them, resolved, read back from HOME as given.
extension WorktreeTests {
    @Test
    func `worktree paths read from HOME as given, so they shorten to the tilde`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        fixture.add(home.path(".tool/worktrees/clean"), branch: "clean")
        let engine = try mac.engine()
        let worktree = try #require(await engine.extras().worktrees.first)
        // The temp folder the fake home is in goes through a symlink, as /var does.
        #expect(engine.policy.tilde(worktree.path) == "~/.tool/worktrees/clean")
        #expect(engine.policy.tilde(worktree.repository) == "~/Workspace/App")
    }

    @Test
    func `a path git resolved reads from HOME even when the real home's name isn't ASCII`() throws {
        let home = FakeHome()
        // HOME is a symlink to a folder whose name takes more bytes than letters.
        home.mkdir(home.outside("Jösé"))
        home.symlink(home.outside("Jösé"), at: home.outside("link"))
        let policy = try PathPolicy(home: home.outside("link"))
        #expect(policy.homeReal.hasSuffix("/Jösé"))
        #expect(WorktreeScanner().fromHome("\(policy.homeReal)/Workspace/App", policy: policy) ==
            "\(policy.home)/Workspace/App")
    }
}
