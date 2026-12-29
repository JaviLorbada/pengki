import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Worktrees by project")
struct WorktreeProjectsTests {
    private let atlas = [
        GitWorktree(named: "big", repository: "/Users/someone/Code/Atlas", kilobytes: 900_000),
        GitWorktree(named: "small", repository: "/Users/someone/Code/Atlas", kilobytes: 100_000),
    ]
    private let pebble = [GitWorktree(named: "only", repository: "/Users/someone/Code/Pebble", kilobytes: 950_000)]
    /// As the kit lists them, the largest first.
    private var worktrees: [GitWorktree] {
        [self.pebble[0], self.atlas[0], self.atlas[1]]
    }

    @Test
    func `the project with the most in its worktrees comes first, each with its number and size`() {
        let projects = WorktreeProjects(self.worktrees, chosen: nil)
        #expect(projects.all.map(\.name) == ["Atlas", "Pebble"])
        #expect(projects.all.map(\.worktrees) == [self.atlas, self.pebble])
        #expect(projects.all.map(\.note) == [
            "2 worktrees, \(SizeText.of(kilobytes: 1_000_000))",
            "1 worktree, \(SizeText.of(kilobytes: 950_000))",
        ])
        #expect(projects.shown == projects.all && projects.chosen == nil && projects.canChoose)
        #expect(projects.rows == self.atlas + self.pebble)
    }

    @Test
    func `only the one chosen shows, and all do once it has no worktrees left`() {
        let projects = WorktreeProjects(self.worktrees, chosen: "/Users/someone/Code/Pebble")
        #expect(projects.shown.map(\.name) == ["Pebble"])
        #expect(projects.rows == self.pebble)
        #expect(projects.all.count == 2)

        let left = WorktreeProjects(self.atlas, chosen: "/Users/someone/Code/Pebble")
        #expect(left.rows == self.atlas && left.chosen == nil && !left.canChoose)
        #expect(WorktreeProjects([], chosen: nil).rows.isEmpty)
    }

    @Test
    func `two repositories with the same name say which folder they are in`() {
        let fork = GitWorktree(named: "fix", repository: "/Users/someone/Forks/Atlas", kilobytes: 5000)
        let projects = WorktreeProjects(self.worktrees + [fork], chosen: nil)
        #expect(projects.all.map(\.name) == ["Code/Atlas", "Pebble", "Forks/Atlas"])
    }
}
