import Foundation
import Testing
@testable import PengkiKit

/// Scripts/tidy.sh on a repository of its own in the fake home, which holds
/// the script and pushes to a folder beside it.
private struct TidyFixture {
    let home = FakeHome()
    let worktrees: WorktreeFixture
    let repository: String

    init() throws {
        // Long enough ago that no worktree counts as used in the last day.
        self.worktrees = WorktreeFixture(self.home, date: "2026-01-01T00:00:00Z")
        self.repository = self.worktrees.repository
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        for file in ["Makefile", "Scripts/tidy.sh"] {
            try self.home.write(
                "\(self.repository)/\(file)",
                String(contentsOf: root.appending(path: file), encoding: .utf8),
            )
        }
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: "\(self.repository)/Scripts/tidy.sh",
        )
        self.worktrees.git(["init", "-q", "--bare", self.home.outside("origin.git")])
        self.worktrees.git(["-C", self.repository, "remote", "add", "origin", self.home.outside("origin.git")])
        self.commitAll(in: self.repository)
        self.push()
    }

    /// A worktree on a branch of the same name.
    func add(_ name: String) -> String {
        self.worktrees.add(self.home.path("worktrees/\(name)"), branch: name)
    }

    /// Moves a worktree's HEAD now, to where it is, as a session at work would.
    func use(_ worktree: String) {
        self.home.git(
            ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-C", worktree, "reset", "-q", "HEAD"],
            environment: self.home.environment,
        )
    }

    func commitAll(in folder: String) {
        self.worktrees.git(["-C", folder, "add", "."])
        self.worktrees.commit(in: folder, "Work")
    }

    func push() {
        self.worktrees.git(["-C", self.repository, "push", "-q", "origin", "main"])
    }

    /// Whether the worktree and its branch are both there, or both gone.
    func has(_ name: String) -> Bool {
        let hasBranch = self.home.exists("\(self.repository)/.git/refs/heads/\(name)")
        #expect(self.home.exists(self.home.path("worktrees/\(name)")) == hasBranch, "\(name)")
        return hasBranch
    }

    /// What `make tidy` prints, run from a shell in the folder as a terminal
    /// would. `gh` stands in for GitHub's: `false` fails, as without a network.
    func tidy(
        _ options: String = "REMOVE=1",
        in folder: String? = nil,
        gh: String = "/usr/bin/false",
    ) throws -> String {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = ["-c", "make -s tidy \(options); echo \"status $?\""]
        process.currentDirectoryURL = URL(fileURLWithPath: folder ?? self.repository)
        process.environment = self.home.environment.merging(["GH": gh]) { $1 }
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let text = try String(decoding: output.fileHandleForReading.readToEnd() ?? Data(), as: UTF8.self)
        #expect(text.hasSuffix("status 0\n"), "\(text)")
        return text
    }
}

@Suite("The tidy script")
struct TidyScriptTests {
    @Test
    func `a worktree with nothing to lose is only reported, then removed with its branch, unless just used`() throws {
        let fixture = try TidyFixture()
        let done = fixture.add("done")
        // Every folder the app says is made again: the two must agree.
        let folders = ProjectSearch.buildFolderNames.union(["dist", ".astro", ".swiftpm"])
        for path in folders.map({ "Package/\($0)/output" }) + [".DS_Store"] {
            fixture.home.write("\(done)/\(path)", "made again")
        }
        fixture.home.write("\(fixture.repository)/.git/info/exclude", folders.joined(separator: "\n"))
        fixture.use(fixture.add("waiting"))
        #expect(try fixture.tidy("").contains("can go"))
        #expect(fixture.has("done"))
        let output = try fixture.tidy()
        #expect(output.contains("removed") && output.contains("used in the last day"))
        #expect(!fixture.has("done") && fixture.has("waiting"))
    }

    @Test(arguments: [
        "README": "changed or untracked", "notes.txt": "changed or untracked", "App/.env": "git ignores App/.env",
    ])
    func `a file that would be lost keeps its worktree`(file: String, reason: String) throws {
        let fixture = try TidyFixture()
        fixture.home.write("\(fixture.add("kept"))/\(file)", "only here")
        #expect(try fixture.tidy().contains(reason))
        #expect(fixture.has("kept"))
    }

    @Test
    func `commits keep a worktree until main has them, under new ids or through a merged pull request`() throws {
        let fixture = try TidyFixture()
        for name in ["rebased", "squashed"] {
            let worktree = fixture.add(name)
            fixture.home.write("\(worktree)/\(name).txt", "work")
            fixture.commitAll(in: worktree)
        }
        fixture.worktrees.commit(in: fixture.repository, "Someone else's")
        fixture.worktrees.git(["-C", fixture.repository, "cherry-pick", "rebased"])
        // git cherry leaves out a merge commit, which may hold work.
        fixture.worktrees.git(["-C", fixture.add("merged"), "merge", "-q", "--no-ff", "-m", "Merge", "rebased"])
        #expect(try fixture.tidy().components(separatedBy: "commits that aren't on main").count == 4)
        fixture.push()
        #expect(try fixture.tidy().components(separatedBy: "commits that aren't on main").count == 3)
        #expect(!fixture.has("rebased") && fixture.has("squashed") && fixture.has("merged"))
        // An answer from GitHub, whatever it is, means the pull request merged.
        #expect(try fixture.tidy(gh: "/bin/echo").contains("removed"))
        #expect(!fixture.has("squashed"))
    }

    @Test
    func `a lock, a program at work in it, a failing git or no way to fetch main keeps a worktree`() throws {
        let fixture = try TidyFixture()
        fixture.worktrees.git(["-C", fixture.repository, "worktree", "lock", fixture.add("locked")])
        let program = Process()
        program.executableURL = URL(fileURLWithPath: "/bin/sleep")
        program.arguments = ["60"]
        program.currentDirectoryURL = URL(fileURLWithPath: fixture.add("busy"))
        try program.run()
        defer { program.terminate() }
        _ = fixture.add("broken")
        fixture.home.write("\(fixture.repository)/.git/worktrees/broken/index", "not an index")
        let output = try fixture.tidy()
        for reason in ["git has locked it", "sleep (\(program.processIdentifier)) is running", "git can't read it"] {
            #expect(output.contains(reason))
        }
        _ = fixture.add("done")
        try FileManager.default.removeItem(atPath: fixture.home.outside("origin.git"))
        #expect(try fixture.tidy().contains("main couldn't be fetched"))
        #expect(["locked", "busy", "broken", "done"].allSatisfy(fixture.has))
    }

    @Test
    func `a worktree removes itself, and only itself`() throws {
        let fixture = try TidyFixture()
        let own = fixture.add("own")
        fixture.use(own)
        _ = fixture.add("other")
        #expect(try fixture.tidy("HERE=1 REMOVE=1", in: own).contains("removed"))
        #expect(!fixture.has("own") && fixture.has("other"))
        #expect(try fixture.tidy("HERE=1 REMOVE=1").contains("main checkout"))
    }
}
