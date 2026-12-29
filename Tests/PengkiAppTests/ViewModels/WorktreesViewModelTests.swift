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
    func `one with nothing to lose is asked about in an alert, and a removal git refuses says why`() async {
        let listings = FakeListings(extras: sampleExtras)
        listings.removes = false
        let worktrees = self.model(listings)
        let worktree = sampleWorktrees[2]
        let question = WorktreeQuestion(worktree: worktree, loss: WorktreeLoss())
        worktrees.askToRemove(worktree)
        #expect(worktrees.alert == question && worktrees.removal.pending == nil)
        #expect(worktrees.selectedPath == worktree.path)

        worktrees.dismissAlert()
        await worktrees.confirm(question)
        #expect(listings.askedToRemove == [worktree.path])
        #expect(worktrees.alert == nil)
        #expect(worktrees.problem?.hasPrefix("Git didn't remove \(worktree.name).") == true)

        // Asking again clears it, and one that goes is no longer selected.
        worktrees.askToRemove(worktree)
        #expect(worktrees.problem == nil)
        listings.removes = true
        await worktrees.confirm(question)
        #expect(worktrees.problem == nil && worktrees.selectedPath == nil)
    }

    @Test(arguments: [["build/mnt"], nil])
    func `one that got a disk since the scan stays, and an alert says so without git's command`(
        disks: [String]?,
    ) async {
        let listings = FakeListings(extras: sampleExtras)
        let worktree = sampleWorktrees[2]
        let loss = WorktreeLoss(mountedDisks: disks)
        listings.losses[worktree.path] = loss
        let worktrees = self.model(listings)
        await worktrees.confirm(WorktreeQuestion(worktree: worktree, loss: WorktreeLoss()))
        #expect(worktrees.alert == WorktreeQuestion(worktree: worktree, loss: loss, isAgain: true))
        #expect(worktrees.alert?.canGo == false && worktrees.problem == nil)
        #expect(listings.askedToRemove.isEmpty)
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
        let reason = try #require(kept.wouldLose)
        #expect(worktrees.removalBlock(for: kept) == "\(reason), so it stays.")
        #expect(worktrees.removalBlock(for: worktree) == nil)
        listings.isScanTaskRunning = true
        #expect(worktrees.removalBlock == "Wait for the scan to finish.")
        #expect(worktrees.removalBlock(for: worktree) == "Wait for the scan to finish.")
        worktrees.askToRemove(worktree)
        #expect(worktrees.alert == nil)

        listings.isScanTaskRunning = false
        #expect(worktrees.removalBlock == nil)
        listings.isScanTaskRunning = true
        let question = WorktreeQuestion(worktree: worktree, loss: WorktreeLoss())
        await worktrees.confirm(question)
        await worktrees.remove(question)
        #expect(listings.askedToRemove.isEmpty)
        #expect(worktrees.problem == "Wait for the scan to finish.")
    }
}
