import Foundation // swiftlint:disable:this unused_import - #expect's string literals need it
import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Worktrees screen")
struct WorktreesViewModelTests {
    private let preferences = Preferences(storage: InMemoryPreferencesStore())

    private func model(
        _ listings: FakeListings,
        finder: RecordingFileRevealer = RecordingFileRevealer(),
    ) -> WorktreesViewModel {
        WorktreesViewModel(scan: listings, preferences: self.preferences, finder: finder)
    }

    @Test
    func `the inspector shows the first worktree with nothing to lose until one is chosen`() {
        let worktrees = self.model(FakeListings(extras: sampleExtras))
        #expect(worktrees.current?.name == "readme-credits-readability-9b0801")
        worktrees.select(sampleWorktrees[0])
        #expect(worktrees.current?.name == "portfolio-copy-typography-ec440f")
    }

    @Test
    func `the arrows move from the worktree shown to the one below or above, stopping at either end`() {
        let worktrees = self.model(FakeListings(extras: sampleExtras))
        // From the first with nothing to lose, the one shown before any is chosen.
        #expect(worktrees.select(.down) == sampleWorktrees[2].path)
        #expect(worktrees.current == sampleWorktrees[2])
        #expect(worktrees.select(.up) == sampleWorktrees[1].path)
        #expect(worktrees.select(.up) == sampleWorktrees[0].path)
        #expect(worktrees.select(.up) == sampleWorktrees[0].path)
        worktrees.select(sampleWorktrees[4])
        #expect(worktrees.select(.down) == sampleWorktrees[4].path)
        #expect(worktrees.current == sampleWorktrees[4])
    }

    @Test
    func `Reveal in Finder opens Finder on the worktree's folder`() {
        let finder = RecordingFileRevealer()
        let worktrees = self.model(FakeListings(extras: sampleExtras), finder: finder)
        worktrees.reveal(sampleWorktrees[2])
        #expect(finder.revealed == [sampleWorktrees[2].path])
    }

    @Test
    func `the sidebar counts only what can go, and the subtitle says what stays`() {
        let worktrees = self.model(FakeListings(extras: sampleExtras))
        // Two of the five have nothing to lose.
        let twoKilobytes: Int64 = 2 * 623_000
        let twoGo = SizeText.of(kilobytes: twoKilobytes)
        let threeStay = SizeText.of(kilobytes: 3 * 623_000)
        #expect(worktrees.subtitle
            == "\(twoGo) in 2 worktrees with nothing to lose. 3 more, \(threeStay), keep work, so they stay.")

        let oneSize = SizeText.of(kilobytes: 623_000)
        let kept = sampleWorktrees[0]
        let removable = sampleWorktrees[1]
        #expect(WorktreeWords.summary([removable, kept])
            == "\(oneSize) in 1 worktree with nothing to lose. 1 more, \(oneSize), keeps work, so it stays.")
        #expect(WorktreeWords.summary([kept]) == "\(oneSize) in 1 worktree. It keeps work, so it stays.")
        #expect(WorktreeWords.summary([removable, removable])
            == "\(SizeText.of(kilobytes: 2 * 623_000)) in 2 worktrees with nothing to lose.")
        #expect(WorktreeWords.summary([]) == "Nothing to remove.")
    }

    @Test
    func `how long without a commit flags a worktree is the setting the other screens use`() {
        let worktrees = self.model(FakeListings(extras: sampleExtras))
        #expect(worktrees.staleDays == 30)
        self.preferences.staleDays = 90
        #expect(worktrees.staleDays == 90)
    }

    @Test
    func `a removal git refuses says why and keeps the sheet open`() async {
        let listings = FakeListings(extras: sampleExtras)
        listings.removes = false
        let worktrees = self.model(listings)
        let worktree = sampleWorktrees[2]
        worktrees.askToRemove(worktree)
        await worktrees.remove(worktree)
        #expect(listings.askedToRemove == [worktree.path])
        #expect(worktrees.removal.pending == worktree)
        #expect(worktrees.removal.error?.hasPrefix("Git didn't remove it.") == true)
        #expect(!worktrees.removal.isRemoving)
    }

    @Test(arguments: [["build/mnt"], nil])
    func `one that got a disk since the scan stays, and the sheet says so without git's command`(
        disks: [String]?,
    ) async throws {
        let listings = FakeListings(extras: sampleExtras)
        let worktree = sampleWorktrees[2]
        listings.losses[worktree.path] = WorktreeLoss(mountedDisks: disks)
        let worktrees = self.model(listings)
        worktrees.askToRemove(worktree)
        #expect(worktrees.removal.pending?.showsCommand == true)

        await worktrees.remove(worktree)
        let held = try #require(worktrees.removal.pending)
        #expect(held == worktree.replacing(mountedDisks: disks))
        #expect(!held.showsCommand && worktrees.removal.error == nil)
        #expect(worktrees.selectedPath == worktree.path)
    }

    @Test
    func `the command to run in Terminal names the worktree by its path`() throws {
        let listings = FakeListings(extras: sampleExtras)
        let worktrees = self.model(listings)
        let worktree = sampleWorktrees[2]
        #expect(worktrees.removalCommand(for: worktree).isEmpty, "no home, no command")
        let fake = FakeApp()
        let policy = try PathPolicy(home: fake.home.path)
        listings.policy = policy
        #expect(worktrees.removalCommand(for: worktree) == worktree.removalCommand(policy: policy))
        #expect(worktrees.removalCommand(for: worktree).contains(worktree.name))
    }

    @Test
    func `Remove says why a worktree can't go: it keeps work, or a scan is running`() async throws {
        let listings = FakeListings(extras: sampleExtras)
        let worktrees = self.model(listings)
        let worktree = sampleWorktrees[2]
        let kept = sampleWorktrees[0]
        let reason = try #require(kept.keptBecause)
        #expect(worktrees.removalBlock(for: kept) == "\(reason), so it stays.")
        #expect(worktrees.removalBlock(for: worktree) == nil)
        listings.isScanTaskRunning = true
        #expect(worktrees.removalBlock == "Wait for the scan to finish.")
        #expect(worktrees.removalBlock(for: worktree) == "Wait for the scan to finish.")
        worktrees.askToRemove(worktree)
        #expect(worktrees.removal.pending == nil)

        listings.isScanTaskRunning = false
        #expect(worktrees.removalBlock == nil)
        worktrees.askToRemove(worktree)
        listings.isScanTaskRunning = true
        await worktrees.remove(worktree)
        #expect(listings.askedToRemove.isEmpty)
        #expect(worktrees.removal.pending == worktree)
        #expect(worktrees.removal.error == nil)
    }
}
