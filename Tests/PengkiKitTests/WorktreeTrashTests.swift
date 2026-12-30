import Foundation
import Testing
@testable import PengkiKit

/// Removing a worktree that holds something only it has: to the Trash, and back.
@Suite("Worktrees to the Trash")
struct WorktreeTrashTests {
    /// Something a worktree can hold that removing it would lose.
    enum Held: CaseIterable {
        case changes
        case ignoredFile
        case commits
        case lock
        case submodule
        case merge
    }

    private let mac = FakeMac()
    private let fixture: WorktreeFixture

    init() {
        self.fixture = WorktreeFixture(self.mac.home)
    }

    private var git: LiveGitClient {
        LiveGitClient(runner: LiveProcessRunner(environment: self.mac.home.environment))
    }

    /// A worktree called `task` that holds `held`, and nothing else to lose.
    private func worktree(holding held: Held) -> String {
        let home = self.mac.home
        let path = self.fixture.add(home.path(".tool/worktrees/task"), branch: held == .commits ? nil : "task")
        switch held {
        case .changes:
            home.write("\(path)/README", "Staged\n")
            self.fixture.git(["-C", path, "add", "README"])
            home.write("\(path)/README", "Not staged\n")
            home.write("\(path)/notes.txt", "draft\n")
        case .ignoredFile:
            home.write("\(path)/.env", "TOKEN=1\n")
        case .commits:
            self.fixture.commit(in: path, "Only here")
            self.fixture.commit(in: path, "And here")
        case .lock:
            self.fixture.git(["-C", self.fixture.repository, "worktree", "lock", "--reason", #"on a "stick""#, path])
        case .submodule:
            let kit = WorktreeFixture(home, at: home.path("Elsewhere/Kit"))
            self.fixture.git([
                "-C", path, "-c", "protocol.file.allow=always", "submodule", "add", "-q", kit.repository, "Kit",
            ])
            self.fixture.commit(in: path, "Kit")
        case .merge:
            home.write("\(self.fixture.repository)/README", "Theirs\n")
            self.fixture.git(["-C", self.fixture.repository, "commit", "-qam", "Theirs"])
            home.write("\(path)/README", "Ours\n")
            self.fixture.git(["-C", path, "commit", "-qam", "Ours"])
            self.fixture.git(["-C", path, "merge", "-q", "main"])
        }
        return path
    }

    private func age(_ path: String, days: Double) throws {
        let date = Date(timeIntervalSinceNow: -days * 24 * 3600)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: path)
    }

    /// All git says of the worktree and its branch, what is staged by its
    /// contents, and every file in the folder with what it holds.
    private func said(of path: String) async throws -> [String] {
        let runner = LiveProcessRunner(environment: self.mac.home.environment)
        let staged = await runner.run("git", ["-C", path, "ls-files", "--stage"])
        let files = try FileManager.default.subpathsOfDirectory(atPath: path).sorted().compactMap { file in
            FileManager.default.contents(atPath: "\(path)/\(file)").map { "\(file): \($0.base64EncodedString())" }
        }
        return try await [
            #require(self.git.worktreeList(in: self.fixture.repository)),
            #require(self.git.status(in: path)),
            #require(staged).text,
        ] + files
    }

    private func listed(_ engine: Engine) async throws -> GitWorktree {
        try #require(await engine.extras().worktrees.first { $0.name == "task" })
    }

    /// The worktree in the Trash, after all it holds was accepted.
    private func trashed(_ engine: Engine) async throws -> TrashedWorktree {
        let worktree = try await self.listed(engine)
        let loss = try #require(await engine.loss(of: worktree))
        guard case let .trashed(trashed) = await engine.removeWorktree(worktree, accepting: loss) else {
            throw CocoaError(.fileWriteUnknown)
        }

        return trashed
    }

    @Test(arguments: Held.allCases)
    func `one that holds something stays until that is accepted, then goes to the Trash and comes back as it was`(
        held: Held,
    ) async throws {
        let path = self.worktree(holding: held)
        let before = try await self.said(of: path)
        let engine = try self.mac.engine()
        let worktree = try await self.listed(engine)
        let loss = try #require(await engine.loss(of: worktree))
        #expect(!loss.isNothing)
        #expect(await engine.removeWorktree(worktree) == .holdsMore(loss))
        #expect(try await self.said(of: path) == before)

        let trashed = try await self.trashed(engine)
        #expect(!self.mac.home.exists(path))
        #expect(await engine.extras().worktrees.isEmpty)
        #expect(!self.mac.tools.log.calls.contains { $0.contains("worktree remove") })
        #expect(await self.git.worktreeList(in: self.fixture.repository)?.contains("locked") == false)

        #expect(await engine.putBack(trashed) == .back)
        #expect(try await self.said(of: path) == before)
        #expect(try await engine.loss(of: self.listed(engine)) == loss)
    }

    @Test
    func `one that holds more than was accepted stays, and says what it holds now`() async throws {
        let path = self.worktree(holding: .changes)
        let engine = try self.mac.engine()
        let worktree = try await self.listed(engine)
        let accepted = try #require(await engine.loss(of: worktree))
        self.mac.home.write("\(path)/.env", "TOKEN=1\n")
        let now = WorktreeLoss(changedFiles: ["README", "notes.txt"], ignoredFiles: [".env"])
        #expect(await engine.removeWorktree(worktree, accepting: accepted) == .holdsMore(now))
        #expect(self.mac.home.exists("\(path)/.env"))
    }

    /// The first look is for the question, the second as the removal starts,
    /// and the third right before the folder moves.
    @Test(arguments: [0, 1, 2])
    func `one with another disk mounted in it stays whatever was accepted, also when it is mounted meanwhile`(
        looksBefore: Int,
    ) async throws {
        let path = self.worktree(holding: .commits)
        let before = try await self.said(of: path)
        let mounts = FakeMounts()
        let engine = try self.mac.engine(mounts: mounts)
        let worktree = try await self.listed(engine)
        let real = try #require(FileSystem.physicalDirectory(path))
        mounts.mount(at: "\(real)/build/mnt", afterReads: looksBefore)

        let told = try #require(await engine.loss(of: worktree))
        #expect(told.mountedDisks == (looksBefore == 0 ? ["build/mnt"] : []))
        let now = WorktreeLoss(commits: 2, mountedDisks: ["build/mnt"])
        #expect(await engine.removeWorktree(worktree, accepting: told) == .holdsMore(now))
        #expect(try await self.said(of: path) == before)
        #expect(!self.mac.home.exists("\(self.fixture.repository)/.git/refs/heads/pengki-task"))

        mounts.fail()
        let unknown = try #require(await engine.loss(of: worktree))
        #expect(await engine.removeWorktree(worktree, accepting: unknown) == .holdsMore(unknown))
        #expect(self.mac.home.exists(path))
    }

    @Test
    func `its branch is free for another folder while it is in the Trash, and isn't taken from it`() async throws {
        let path = self.worktree(holding: .changes)
        let engine = try self.mac.engine()
        let trashed = try await self.trashed(engine)
        self.fixture.git(["-C", self.fixture.repository, "switch", "-q", "task"])
        let list = try #require(await self.git.worktreeList(in: self.fixture.repository))
        #expect(list.contains("branch refs/heads/task"))

        #expect(await engine.putBack(trashed) == .incomplete)
        #expect(self.mac.home.exists("\(path)/notes.txt"))
        #expect(try await self.listed(engine).branch == nil)
    }

    @Test(arguments: [(".env", ".env"), ("Config/keys.txt", "Config/keys.txt"), ("Config/keys.txt", "Config")])
    func `a file git ignored is as it was, also when its branch got one in its place meanwhile`(
        file: String,
        committed: String,
    ) async throws {
        let home = self.mac.home
        let path = self.fixture.add(home.path(".tool/worktrees/task"), branch: "task")
        home.write("\(path)/.gitignore", ".env\nConfig/\n")
        self.fixture.git(["-C", path, "commit", "-qam", "Ignore them"])
        home.write("\(path)/\(file)", "TOKEN=1\n")
        let engine = try self.mac.engine()
        let trashed = try await self.trashed(engine)

        let repository = self.fixture.repository
        self.fixture.git(["-C", repository, "switch", "-q", "task"])
        home.write("\(repository)/\(committed)", "TOKEN=\n")
        self.fixture.git(["-C", repository, "add", "-f", committed])
        self.fixture.commit(in: repository, "A template")
        self.fixture.git(["-C", repository, "switch", "-q", "main"])

        // Git refuses the branch, as it would write over the file.
        #expect(await engine.putBack(trashed) == .incomplete)
        #expect(try String(contentsOfFile: "\(path)/\(file)", encoding: .utf8) == "TOKEN=1\n")
        #expect(try await self.listed(engine).branch == nil)
    }

    @Test
    func `its branch is free too when it names git's folder from where it is`() async throws {
        let path = self.worktree(holding: .changes)
        self.mac.home.write("\(path)/.git", "gitdir: ../../../Workspace/App/.git/worktrees/task\n")
        let before = try await self.said(of: path)
        let engine = try self.mac.engine()
        let trashed = try await self.trashed(engine)
        #expect(trashed.branch == "task")
        #expect(await engine.putBack(trashed) == .back)
        #expect(try await self.said(of: path) == before)
    }

    @Test
    func `commits on no branch stay on one made for them, whatever becomes of the worktree`() async throws {
        let taken = "pengki-task"
        self.fixture.git(["-C", self.fixture.repository, "branch", taken])
        _ = self.worktree(holding: .commits)
        let engine = try self.mac.engine()
        let trashed = try await self.trashed(engine)
        #expect(trashed.keptBranch == "pengki-task-2")
        self.fixture.git(["-C", self.fixture.repository, "worktree", "prune"])
        self.fixture.git(["-C", self.fixture.repository, "switch", "-q", "pengki-task-2"])
        #expect(self.mac.home.exists("\(self.fixture.repository)/.git/refs/heads/pengki-task-2"))
        self.fixture.git(["-C", self.fixture.repository, "switch", "-q", "--detach"])
        self.fixture.git(["-C", self.fixture.repository, "branch", "-D", "pengki-task-2"])
        #expect(await self.git.commitsOnNoBranch(in: self.fixture.repository) == 2)
    }
}

/// What git keeps of a worktree in the Trash, or can't say of one.
extension WorktreeTrashTests {
    @Test
    func `git keeps its record of an old worktree in the Trash, and one it forgot comes back as files`() async throws {
        let path = self.worktree(holding: .ignoredFile)
        let index = "\(self.fixture.repository)/.git/worktrees/task/index"
        // Nothing touched for so long that `git status` has no reason to write the index.
        for file in ["README", ".gitignore"] {
            try self.age("\(path)/\(file)", days: 300)
        }
        _ = await self.git.status(in: path)
        try self.age(index, days: 200)
        let engine = try self.mac.engine()
        let trashed = try await self.trashed(engine)
        self.fixture.git(["-C", self.fixture.repository, "worktree", "prune", "--expire", "3.months.ago"])
        #expect(self.mac.home.exists(index))

        self.fixture.git(["-C", self.fixture.repository, "worktree", "prune"])
        #expect(await engine.putBack(trashed) == .forgotten)
        #expect(self.mac.home.exists("\(path)/.env"))
    }

    @Test
    func `an old one whose index git can't write stays in its record too, and comes back as it was`() async throws {
        let path = self.worktree(holding: .changes)
        let index = "\(self.fixture.repository)/.git/worktrees/task/index"
        // As a git that crashed leaves it.
        self.mac.home.write("\(index).lock", "")
        let before = try await self.said(of: path)
        try self.age(index, days: 200)
        let engine = try self.mac.engine()
        let trashed = try await self.trashed(engine)
        self.fixture.git(["-C", self.fixture.repository, "worktree", "prune", "--expire", "3.months.ago"])
        #expect(self.mac.home.exists(index))
        #expect(await engine.putBack(trashed) == .back)
        #expect(try await self.said(of: path) == before)
    }

    @Test
    func `one whose commits git can't read goes once that is accepted, and comes back`() async throws {
        let path = self.worktree(holding: .commits)
        let engine = try self.mac.engine()
        let worktree = try await self.listed(engine)
        // Git still lists it, but can't read the commit it is at.
        let head = "\(self.fixture.repository)/.git/worktrees/task/HEAD"
        self.mac.home.write(head, String(repeating: "1", count: 40) + "\n")
        let loss = try #require(await engine.loss(of: worktree))
        #expect(loss.commits == nil)
        #expect(await engine.removeWorktree(worktree) == .holdsMore(loss))
        #expect(self.mac.home.exists("\(path)/README"))

        let trashed = try await self.trashed(engine)
        #expect(trashed.keptBranch == nil && !self.mac.home.exists(path))
        #expect(await engine.putBack(trashed) == .back)
        #expect(self.mac.home.exists("\(path)/README"))
    }

    @Test
    func `one that can't come back says why, and can be tried again unless it left the Trash`() async throws {
        let home = self.mac.home
        let path = self.worktree(holding: .changes)
        let before = try await self.said(of: path)
        let engine = try self.mac.engine()
        var trashed = try await self.trashed(engine)
        home.write("\(path)/new", "new\n")
        #expect(await engine.putBack(trashed) == .replaced)
        #expect(FileSystem.childNames(path) == ["new"])
        try FileManager.default.removeItem(atPath: path)

        // As with the Trash on a disk that isn't there for a moment.
        let trash = self.mac.tools.trashFolder
        try FileManager.default.moveItem(atPath: trash, toPath: home.outside("away"))
        #expect(await engine.putBack(trashed) == .failed)
        try FileManager.default.moveItem(atPath: home.outside("away"), toPath: trash)
        #expect(await engine.putBack(trashed) == .back)
        #expect(try await self.said(of: path) == before)

        trashed = try await self.trashed(engine)
        try FileManager.default.removeItem(atPath: #require(trashed.folder.trashed))
        #expect(await engine.putBack(trashed) == .missing)
        #expect(!home.exists(path))
    }

    /// Git may stop answering before Pengki has its list, or right after.
    @Test(arguments: [false, true])
    func `one that comes back while git doesn't answer isn't said to be forgotten, nor as it was`(
        isListed: Bool,
    ) async throws {
        let path = self.worktree(holding: .lock)
        let trashed = try await self.trashed(self.mac.engine())
        #expect(trashed.branch == "task" && trashed.lock != nil)
        let git = self.git
        self.mac.tools.gitAnswer = { folder, question in
            isListed && question == "worktree list" ? await git.worktreeList(in: folder) : nil
        }
        #expect(try await self.mac.engine().putBack(trashed) == .incomplete)
        #expect(self.mac.home.exists("\(path)/README"))

        // It is still a worktree, which git says once it answers.
        self.mac.tools.gitAnswer = nil
        #expect(try await self.listed(self.mac.engine()).branch == nil)
    }

    @Test
    func `one git would forget at once stays`() async throws {
        let path = self.worktree(holding: .commits)
        let engine = try self.mac.engine()
        let worktree = try await self.listed(engine)
        let loss = try #require(await engine.loss(of: worktree))
        let gitFolder = "\(self.fixture.repository)/.git/worktrees/task"
        self.mac.home.write("\(gitFolder)/index.lock", "")
        try FileManager.default.removeItem(atPath: "\(gitFolder)/index")
        let accepted = try #require(await engine.loss(of: worktree))
        #expect(await engine.removeWorktree(worktree, accepting: accepted) == .failed)
        #expect(loss.commits == 2 && self.mac.home.exists("\(path)/README"))
        #expect(!self.mac.home.exists("\(self.fixture.repository)/.git/refs/heads/pengki-task"))
    }

    @Test
    func `what git couldn't say then and can now is news, and less than was said isn't`() {
        let known = WorktreeLoss(changedFiles: ["a", "b"], ignoredFiles: nil, commits: 2, lock: "a build")
        #expect(known.isCovered(by: known))
        #expect(WorktreeLoss(changedFiles: ["b"], commits: 1).isCovered(by: known))
        #expect(!WorktreeLoss(changedFiles: ["c"]).isCovered(by: known))
        #expect(!WorktreeLoss(changedFiles: nil).isCovered(by: known))
        #expect(!WorktreeLoss(ignoredFiles: [".env"]).isCovered(by: known))
        #expect(!WorktreeLoss(commits: 3).isCovered(by: known))
        #expect(!WorktreeLoss(commits: nil).isCovered(by: known))
        #expect(!WorktreeLoss(hasSubmodules: true).isCovered(by: known))
        #expect(!WorktreeLoss(lock: "another").isCovered(by: known))
        let disk = WorktreeLoss(mountedDisks: ["build/mnt"])
        #expect(!disk.isCovered(by: disk))
    }
}
