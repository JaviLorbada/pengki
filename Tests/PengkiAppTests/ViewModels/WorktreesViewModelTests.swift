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
    func `the subtitle counts all of them, and how many have something to lose`() {
        let worktrees = self.model(FakeListings(extras: sampleExtras))
        #expect(worktrees.subtitle
            == "\(SizeText.of(kilobytes: 5 * 623_000)) in 5 worktrees. 3 hold work that's nowhere else.")
        let one = SizeText.of(kilobytes: 623_000)
        #expect(WorktreeWords.summary([sampleWorktrees[0]])
            == "\(one) in 1 worktree. 1 holds work that's nowhere else.")
        #expect(WorktreeWords.summary([sampleWorktrees[1]]) == "\(one) in 1 worktree.")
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
        await worktrees.askToRemove(worktree)
        #expect(worktrees.alert == question && worktrees.removal.pending == nil)
        #expect(worktrees.selectedPath == worktree.path)

        worktrees.dismissAlert()
        await worktrees.confirm(question)
        #expect(listings.askedToRemove == [worktree.path])
        #expect(worktrees.alert == nil)
        #expect(worktrees.problem?.hasPrefix("Git didn't remove \(worktree.title).") == true)

        // Asking again clears it, and one that goes is no longer selected.
        await worktrees.askToRemove(worktree)
        #expect(worktrees.problem == nil)
        listings.removes = true
        await worktrees.confirm(question)
        #expect(worktrees.problem == nil && worktrees.selectedPath == nil)
    }

    @Test
    func `one git can't say anything about is not asked about, and the list says why`() async {
        let listings = FakeListings(extras: sampleExtras)
        listings.canLook = false
        let worktrees = self.model(listings)
        let worktree = sampleWorktrees[2]
        await worktrees.askToRemove(worktree)
        #expect(worktrees.alert == nil && worktrees.removal.pending == nil)
        #expect(worktrees.problem == "Couldn't check what \(worktree.title) holds, so it stays. Scan again, in case it "
            + "changed since it was listed.")

        listings.canLook = true
        await worktrees.askToRemove(worktree)
        #expect(worktrees.alert != nil && worktrees.problem == nil)
    }

    @Test(arguments: [true, false])
    func `an answer that comes after another worktree was asked about is dropped`(canLook: Bool) async {
        let listings = FakeListings(extras: sampleExtras)
        let worktrees = self.model(listings)
        let first = sampleWorktrees[0]
        let second = sampleWorktrees[2]
        // Two things to lose take the sheet, and the second question an alert.
        listings.losses[first.path] = WorktreeLoss(changedFiles: ["README"], ignoredFiles: [".env"])
        listings.whileLooking = { worktree in
            if worktree == first {
                await worktrees.askToRemove(second)
                listings.canLook = canLook
            }
        }
        await worktrees.askToRemove(first)
        #expect(worktrees.alert == WorktreeQuestion(worktree: second, loss: WorktreeLoss()))
        #expect(worktrees.removal.pending == nil && worktrees.problem == nil)
        #expect(worktrees.selectedPath == second.path)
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
    func `nothing is asked or removed while a scan or another removal runs`() async {
        let listings = FakeListings(extras: sampleExtras)
        let worktrees = self.model(listings)
        let worktree = sampleWorktrees[2]
        listings.isRemovingListing = true
        #expect(worktrees.removalBlock == "Wait for the last removal to finish.")
        listings.isScanTaskRunning = true
        #expect(worktrees.removalBlock == "Wait for the scan to finish.")
        await worktrees.askToRemove(worktree)
        #expect(worktrees.alert == nil && worktrees.removal.pending == nil)

        let question = WorktreeQuestion(worktree: worktree, loss: WorktreeLoss())
        await worktrees.confirm(question)
        await worktrees.remove(question)
        #expect(listings.askedToRemove.isEmpty)
        #expect(worktrees.problem == "Wait for the scan to finish.")
    }
}

/// A worktree with something to lose: the question, the Trash and Put Back.
extension WorktreesViewModelTests {
    private var worktree: GitWorktree {
        sampleWorktrees[0]
    }

    private var one: WorktreeLoss {
        WorktreeLoss(changedFiles: ["README"])
    }

    private var two: WorktreeLoss {
        WorktreeLoss(changedFiles: ["README"], ignoredFiles: [".env"])
    }

    @Test
    func `one thing to lose is named in an alert, more in a sheet, and nothing goes until confirmed`() async throws {
        for (loss, isBrief) in [(self.one, true), (self.two, false)] {
            let listings = FakeListings(extras: sampleExtras)
            listings.losses[self.worktree.path] = loss
            let worktrees = self.model(listings)
            await worktrees.askToRemove(self.worktree)
            let question = try #require(isBrief ? worktrees.alert : worktrees.removal.pending)
            #expect(question == WorktreeQuestion(worktree: self.worktree, loss: loss))
            #expect((worktrees.alert == nil) != isBrief && (worktrees.removal.pending == nil) == isBrief)
            #expect(listings.askedToRemove.isEmpty && worktrees.selectedPath == self.worktree.path)

            worktrees.dismissAlert()
            if isBrief {
                await worktrees.confirm(question)
            } else {
                await worktrees.remove(question)
            }
            #expect(listings.askedToRemove == [self.worktree.path])
            #expect(worktrees.alert == nil && worktrees.removal.pending == nil && worktrees.removing == nil)
            let size = SizeText.of(kilobytes: 623_000)
            #expect(worktrees.trashedText == "Moved \(self.worktree.title) to the Trash, \(size).")
            #expect(worktrees.selectedPath == nil)

            await worktrees.putBack()
            #expect(worktrees.trashedText == nil && worktrees.problem == nil)
            #expect(worktrees.worktrees.contains(self.worktree))
        }
    }

    @Test
    func `one that holds more by then is asked about again, each time`() async throws {
        let listings = FakeListings(extras: sampleExtras)
        let worktrees = self.model(listings)
        await worktrees.askToRemove(self.worktree)
        for loss in [self.one, self.two] {
            let asked = try #require(worktrees.alert)
            worktrees.dismissAlert()
            listings.losses[self.worktree.path] = loss
            await worktrees.confirm(asked)
            let again = WorktreeQuestion(worktree: self.worktree, loss: loss, isAgain: true)
            #expect([worktrees.alert, worktrees.removal.pending].compactMap(\.self) == [again])
        }

        // The sheet asks again in place, whatever is left to say.
        let sheet = try #require(worktrees.removal.pending)
        let other = WorktreeLoss(ignoredFiles: [".env", ".idea/"])
        listings.losses[self.worktree.path] = other
        await worktrees.remove(sheet)
        #expect(worktrees.removal.pending == WorktreeQuestion(worktree: self.worktree, loss: other, isAgain: true))
        #expect(worktrees.alert == nil && worktrees.removal.error == nil && worktrees.problem == nil)
        #expect(listings.askedToRemove.isEmpty && worktrees.trashed.isEmpty)
        #expect(worktrees.selectedPath == self.worktree.path)
    }

    @Test
    func `one with another disk in it says to eject it, and stays if the disk was mounted after the question`() async {
        let listings = FakeListings(extras: sampleExtras)
        let worktrees = self.model(listings)
        let disk = WorktreeLoss(changedFiles: ["README"], mountedDisks: ["build/mnt"])
        listings.losses[self.worktree.path] = disk
        await worktrees.askToRemove(self.worktree)
        #expect(worktrees.alert == WorktreeQuestion(worktree: self.worktree, loss: disk))
        #expect(worktrees.alert?.canGo == false && worktrees.removal.pending == nil)

        worktrees.dismissAlert()
        let again = WorktreeQuestion(worktree: self.worktree, loss: disk, isAgain: true)
        await worktrees.confirm(WorktreeQuestion(worktree: self.worktree, loss: self.one))
        #expect(worktrees.alert == again)
        await worktrees.remove(WorktreeQuestion(worktree: self.worktree, loss: self.two))
        #expect(worktrees.removal.pending == again)
        #expect(listings.askedToRemove.isEmpty && worktrees.trashed.isEmpty)
    }

    @Test
    func `what can't move to the Trash or back is said, and Put Back can be tried again`() async {
        let listings = FakeListings(extras: sampleExtras)
        let worktrees = self.model(listings)
        let question = WorktreeQuestion(worktree: self.worktree, loss: self.two)
        listings.removes = false
        await worktrees.remove(question)
        #expect(worktrees.removal.error == question.failure)
        await worktrees.confirm(question)
        #expect(worktrees.problem == question.failure)

        listings.removes = true
        listings.losses[self.worktree.path] = question.loss
        await worktrees.confirm(question)
        listings.putsBack = .failed
        await worktrees.putBack()
        #expect(worktrees.problem
            == "Couldn't put back \(self.worktree.title). Look in the Trash, unless it was emptied.")
        #expect(worktrees.trashed.count == 1)

        listings.putsBack = .replaced
        await worktrees.putBack()
        #expect(worktrees.problem == "Something new is in the same place, and Pengki never replaces it. "
            + "Still in the Trash: \(self.worktree.title).")
        #expect(worktrees.trashed.count == 1)

        listings.putsBack = .forgotten
        await worktrees.putBack()
        #expect(
            worktrees.problem == "\(self.worktree.title): the files are back, but git no longer takes the folder for "
                + "a worktree.",
        )
        #expect(worktrees.trashed.isEmpty)
    }

    @Test
    func `one that left the Trash is no longer offered to put back, and that is said`() async {
        let listings = FakeListings(extras: sampleExtras)
        let worktrees = self.model(listings)
        listings.losses[self.worktree.path] = self.two
        await worktrees.confirm(WorktreeQuestion(worktree: self.worktree, loss: self.two))
        listings.putsBack = .missing
        await worktrees.putBack()
        #expect(worktrees.problem
            == "No longer in the Trash, so Pengki can't put back: \(self.worktree.title).")
        #expect(worktrees.trashed.isEmpty && worktrees.trashedText == nil)
    }

    @Test
    func `one that came back without git's part says what may be missing`() async {
        let listings = FakeListings(extras: sampleExtras)
        let worktrees = self.model(listings)
        listings.losses[self.worktree.path] = self.two
        await worktrees.confirm(WorktreeQuestion(worktree: self.worktree, loss: self.two))
        listings.putsBack = .incomplete
        await worktrees.putBack()
        #expect(
            worktrees.problem == "\(self.worktree.title): the files are back, but the branch or lock may not be: the "
                + "branch moved on or is in use, or git didn't answer.",
        )
        #expect(worktrees.trashed.isEmpty && worktrees.worktrees.contains(self.worktree))
    }

    @Test(arguments: [false, true])
    func `another folder that took its place is said above the list, with where it went`(isSheet: Bool) async {
        let listings = FakeListings(extras: sampleExtras)
        let worktrees = self.model(listings)
        listings.losses[self.worktree.path] = self.two
        listings.keptWarning = "It is in the Trash: ~/.Trash/task"
        let question = WorktreeQuestion(worktree: self.worktree, loss: self.two)
        if isSheet {
            await worktrees.askToRemove(self.worktree)
            await worktrees.remove(question)
        } else {
            await worktrees.confirm(question)
        }
        #expect(worktrees.problem == "It is in the Trash: ~/.Trash/task")
        #expect(worktrees.removal.pending == nil && worktrees.removal.error == nil && worktrees.trashed.isEmpty)
    }
}

/// The list by project, and the filter that shows only one.
extension WorktreesViewModelTests {
    private var pebble: GitWorktree {
        GitWorktree(named: "only", repository: "/Users/someone/Code/Pebble", kilobytes: 4_000_000)
    }

    private func byProject() -> WorktreesViewModel {
        self.model(FakeListings(extras: sampleExtras.replacing(worktrees: [self.pebble] + sampleWorktrees)))
    }

    @Test
    func `the arrows go through one section into the next, and only through what the filter shows`() {
        let worktrees = self.byProject()
        #expect(worktrees.projects.all.map(\.name) == ["Pebble", "portfolio"])
        worktrees.select(self.pebble)
        #expect(worktrees.select(.down) == sampleWorktrees[0].path)
        #expect(worktrees.select(.up) == self.pebble.path)

        worktrees.project = self.pebble.repository
        #expect(worktrees.select(.down) == self.pebble.path)
    }

    @Test
    func `under a filter only what it shows can be selected, counted or removed`() {
        let worktrees = self.byProject()
        worktrees.select(sampleWorktrees[0])
        worktrees.project = self.pebble.repository
        #expect(worktrees.current == self.pebble)
        #expect(worktrees.subtitle
            == "\(SizeText.of(kilobytes: 4_000_000)) in 1 worktree.")

        // One opened from Biggest things shows, whatever the filter hid.
        worktrees.select(sampleWorktrees[3])
        #expect(worktrees.project == nil)
        #expect(worktrees.current == sampleWorktrees[3])
        #expect(worktrees.subtitle.hasSuffix("in 6 worktrees. 3 hold work that's nowhere else."))
    }

    @Test
    func `a project left without worktrees gives way to all of them`() {
        let listings = FakeListings(extras: sampleExtras.replacing(worktrees: [self.pebble] + sampleWorktrees))
        let worktrees = self.model(listings)
        worktrees.project = self.pebble.repository
        #expect(worktrees.projects.shown.map(\.name) == ["Pebble"])
        listings.extras = sampleExtras
        #expect(worktrees.project == nil && worktrees.projects.rows == sampleWorktrees)
    }
}
