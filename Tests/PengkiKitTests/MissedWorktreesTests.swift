import Foundation
import System
import Testing
@testable import PengkiKit

/// What keeps a scan from build folders in worktrees: it says so, and no size
/// claims to be all there is.
@Suite("Build folders a scan couldn't get to in worktrees")
struct MissedWorktreesTests {
    private let builds = WorktreeBuilds()

    /// Comes to an entry two folders down that it can't look at.
    private struct FailingWalk: FolderWalking {
        let error: Errno?

        func walk(_ root: String, _ visit: (FileTree.Entry) -> FileTree.Decision) {
            _ = visit(FileTree.Entry(path: "\(root)/a/b", name: "b", level: 2, kind: .error, error: self.error))
        }
    }

    private func unlisted(_ repository: String) -> String {
        "Couldn't list the worktrees of \(repository), so build folders in them may be missing."
    }

    @Test(arguments: ["Closed", ".build", "build"], [0, 0o300, 0o400] as [mode_t])
    func `a closed folder in one is named once, whatever it lets be seen`(folder: String, mode: mode_t) async throws {
        let worktree = self.builds.worktree
        self.builds.build(in: worktree)
        self.builds.build(in: "\(worktree)/Closed/One")
        self.builds.build(in: "\(worktree)/Closed/Two")
        self.builds.mac.home.fillXcodeBuild("\(worktree)/build")
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        unsafe chmod("\(worktree)/\(folder)", mode)
        defer { unsafe chmod("\(worktree)/\(folder)", 0o755) }

        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(!result.sizeKnown)
        #expect(warnings == ["Couldn't open \(worktree)/\(folder), so build folders may be missing."])
    }

    @Test
    func `a closed worktree inside another is named once`() async throws {
        let inner = self.builds.fixture.add("\(self.builds.worktree)/Inner", branch: "inner")
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        unsafe chmod(inner, 0)
        defer { unsafe chmod(inner, 0o755) }

        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(!result.sizeKnown)
        #expect(warnings == ["Couldn't open the worktree \(inner), so build folders in it may be missing."])
    }

    @Test(arguments: [
        (error: Errno.permissionDenied, isMissed: true),
        (error: .noSuchFileOrDirectory, isMissed: false),
        (error: nil, isMissed: false),
    ])
    func `what is gone by the time the walk looks, or goes round in a circle, hides nothing`(
        _ entry: (error: Errno?, isMissed: Bool),
    ) async {
        func search(claimed: Set<String>?) -> ProjectSearch {
            ProjectSearch(roots: ["/w"], homeReal: "/home", claimed: claimed, walker: FailingWalk(error: entry.error))
        }
        let worktrees = search(claimed: [])
        let projects = search(claimed: nil)
        for search in [worktrees, projects] {
            await search.walk(names: [".build"]) { _, _ in }
        }
        #expect(worktrees.hasMissedFolders == entry.isMissed)
        #expect(!projects.hasMissedFolders)
    }

    @Test
    func `one called like a build folder, whose .git can't be read, hides those in it`() async throws {
        let inner = self.builds.fixture.add("\(self.builds.worktree)/build", branch: "inner")
        self.builds.build(in: "\(inner)/Tool")
        unsafe chmod("\(inner)/.git", 0)

        let (result, warnings) = try await self.builds.scan(with: self.builds.mac.engine(clock: self.builds.later))
        #expect(!result.sizeKnown)
        #expect(warnings == ["Skipped \(inner): Pengki couldn't read its .git, so it may be a git worktree."])
    }

    @Test(arguments: [
        (closed: ".git/worktrees/feature/gitdir", isBelowAnother: false),
        (closed: ".git/worktrees/feature", isBelowAnother: false),
        (closed: ".git/worktrees", isBelowAnother: false),
        (closed: ".git", isBelowAnother: false),
        (closed: ".git", isBelowAnother: true),
    ])
    func `git's list is short, though it doesn't fail, when it can't read what it keeps for one`(
        _ repository: (closed: String, isBelowAnother: Bool),
    ) async throws {
        if repository.isBelowAnother {
            // Past a .git it can't read, git answers for this one.
            self.builds.mac.home.git(["init", "-q", self.builds.home])
        }
        let folder = self.builds.build(in: self.builds.worktree)
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        #expect(try await self.builds.scan(with: engine).result.paths == [folder])
        let closed = "\(self.builds.fixture.repository)/\(repository.closed)"
        unsafe chmod(closed, 0)
        defer { unsafe chmod(closed, 0o755) }

        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(!result.sizeKnown)
        #expect(warnings == [self.unlisted("\(self.builds.home)/Workspace/App")])
    }

    @Test(arguments: [true, false])
    func `git goes on to the repository above an invalid .git, whose worktrees a failed list may miss`(
        hasWorktree: Bool,
    ) async throws {
        let above = WorktreeFixture(self.builds.mac.home, at: self.builds.home)
        if hasWorktree {
            above.add("\(self.builds.home)/.agent/worktrees/above", branch: "above")
        }
        let invalid = "\(self.builds.home)/Workspace/Subproject"
        self.builds.mac.home.mkdir("\(invalid)/.git")
        self.builds.mac.tools.gitAnswer = { folder, _ in folder == invalid ? nil : "" }

        let (result, warnings) = try await self.builds.scan(with: self.builds.mac.engine(clock: self.builds.later))
        #expect(result.sizeKnown == !hasWorktree)
        #expect(warnings == (hasWorktree ? [self.unlisted(invalid)] : []))
    }

    @Test
    func `a commondir has git list another repository's worktrees, so only those can be missing`() async throws {
        let home = self.builds.mac.home
        let named = WorktreeFixture(home, at: "\(self.builds.home)/Elsewhere/Tool")
        named.add("\(self.builds.home)/.agent/worktrees/tool", branch: "tool")
        let sharing = "\(self.builds.home)/Workspace/Sharing"
        home.git(["init", "-q", sharing])
        home.write("\(sharing)/.git/commondir", "../../../Elsewhere/Tool/.git\n")
        let ignored = "\(sharing)/.git/worktrees/ignored/gitdir"
        home.write(ignored, "")
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        unsafe chmod(ignored, 0)
        let complete = try await self.builds.scan(with: engine)
        #expect(complete.result.sizeKnown)
        #expect(complete.warnings == [])

        unsafe chmod(ignored, 0o644)
        unsafe chmod("\(named.repository)/.git/worktrees/tool/gitdir", 0)
        let short = try await self.builds.scan(with: engine)
        #expect(!short.result.sizeKnown)
        #expect(short.warnings == [self.unlisted(sharing)])
    }
}
