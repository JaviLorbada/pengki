import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Why the menu bar panel asks first")
struct PanelQuestionTests {
    @Test
    func `Clean asks first about a cache with a worktree's commits, unless a folder holds a repository too`() {
        let kept = { (item: Item, path: String, worktrees: [String]?) in
            ItemResult(
                item: item,
                paths: [path],
                kilobytes: 3000,
                location: "",
                kept: [KeptFolder(path: path, repository: "\(path)/Tool", kilobytes: 3000, worktrees: worktrees)],
            )
        }
        let cache = kept(.swiftpmCache, "/caches/org.swift.swiftpm", ["/code/Fix"])
        let question = { (results: [ItemResult]) in
            PanelCaches(Tally(measured: results), chosen: [.swiftPackages]).question(running: [])
        }
        #expect(question([cache]) == .keptCommits)
        #expect(question([cache, kept(.swiftpmBuilds, "/code/Ledger/.build", nil)]) == .keptFolder)
        #expect(PanelQuestion.keptCommits.line == "A cache has a git worktree's commits, so Clean asks first.")
    }
}
