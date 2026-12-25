import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Cleaning where a development build deletes nothing for good")
struct CleaningModelProtectedHomeTests {
    private let rows = FakeScanRows([ItemResult(.homebrew, kilobytes: 8), ItemResult(.npmCache, kilobytes: 16)])

    init() {
        self.rows.deletesForGood = false
    }

    @Test
    func `the Trash stays on there, whatever was saved or chosen`() async {
        let cleaning = CleaningModel(
            scan: self.rows,
            marks: FakeMarking(),
            apps: FakeRunningApps(),
            moveToTrash: false,
        )
        #expect(cleaning.moveToTrash, "saved as off")
        cleaning.moveToTrash = false
        #expect(cleaning.moveToTrash, "turned off")
        #expect(cleaning.trashChoice.isFixed)

        await cleaning.requestClean([.npmCache])
        await Condition { self.rows.rows[.npmCache]?.state == .cleaned }.met()
        #expect(self.rows.rows[.npmCache]?.canPutBack == true)
        #expect(cleaning.deletedThisSession == 0)
    }

    @Test
    func `what its own tool deletes stays there, and the rest is cleaned`() async {
        let cleaning = CleaningModel(scan: self.rows, marks: FakeMarking(), apps: FakeRunningApps(), moveToTrash: true)
        let reason = ProtectedHome.skipped(.homebrew)
        await cleaning.requestClean([.homebrew])
        #expect(cleaning.cleanNotice?.message == reason)
        #expect(cleaning.pendingClean == nil)
        #expect(self.rows.cleansBegun == 0)

        cleaning.dismissCleanNotice()
        await cleaning.requestClean([.homebrew, .npmCache])
        await Condition { cleaning.cleanNotice != nil }.met()
        #expect(cleaning.cleanNotice?.message == reason)
        #expect(self.rows.cleaner.cleaned == [.npmCache])
        #expect(self.rows.rows[.homebrew]?.isLive == true)
    }
}
