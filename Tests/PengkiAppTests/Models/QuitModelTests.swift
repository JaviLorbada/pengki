import PengkiKit
import Testing
@testable import PengkiApp

/// What each way to quit does while a scan or a clean runs, with fakes for
/// both, for the record, for the question and for the app.
@MainActor
@Suite("Quitting")
struct QuitModelTests {
    private let scan = FakeScanStopping()
    private let record = FakeRecordWriting()
    private let asker = FakeQuitAsker()
    private let app = FakeActivator()

    private func quit(during cleaning: FakeCleanStopping) -> QuitModel {
        QuitModel(scan: self.scan, cleaning: cleaning, record: self.record, asker: self.asker, app: self.app)
    }

    private static func second(of count: Int = 5) -> CleanProgress {
        CleanProgress(item: .npmCache, number: 2, count: count)
    }

    @Test
    func `with nothing running it quits at once`() {
        #expect(self.quit(during: FakeCleanStopping(isCleaning: false)).requested(bySystem: false) == .now)
        #expect(self.asker.timesAsked == 0)
    }

    @Test
    func `a scan is stopped once, however often quitting is asked for`() async {
        self.scan.isScanTaskRunning = true
        let quit = self.quit(during: FakeCleanStopping(isCleaning: false))
        #expect(quit.requested(bySystem: false) == .later)
        #expect(quit.requested(bySystem: false) == .later)
        await quit.held?.value
        #expect(self.scan.stops == 1)
        #expect(self.app.resumedQuits == 1)
    }

    @Test
    func `quitting goes ahead after two seconds, though a scan's tool hasn't ended`() async {
        self.scan.isScanTaskRunning = true
        self.scan.neverEnds = true
        let quit = self.quit(during: FakeCleanStopping(isCleaning: false))
        let asked = ContinuousClock.now
        #expect(quit.requested(bySystem: false) == .later)
        await Condition { self.app.resumedQuits == 1 }.met()
        #expect(ContinuousClock.now - asked >= .seconds(2))
    }

    @Test
    func `during a clean it asks once, and says how far the clean is as it moves on`() async {
        let cleaning = FakeCleanStopping(Self.second())
        let quit = self.quit(during: cleaning)
        #expect(quit.requested(bySystem: false) == .stay)
        #expect(quit.requested(bySystem: false) == .stay)
        await Condition { self.asker.prompt == QuitPrompt(Self.second()) }.met()

        let third = CleanProgress(item: .homebrew, number: 3, count: 5)
        cleaning.progress = third
        await Condition { self.asker.prompt == QuitPrompt(third) }.met()
        #expect(self.asker.timesAsked == 1)
        #expect(!self.app.terminated)
        self.asker.answer(.cancel)
        await quit.question?.value
    }

    @Test
    func `a clean is asked about though a scan's listings still load, and those stop as it quits`() async {
        self.scan.isScanTaskRunning = true
        let quit = self.quit(during: FakeCleanStopping(Self.second()))
        #expect(quit.requested(bySystem: false) == .stay)
        await Condition { self.asker.prompt != nil }.met()
        #expect(self.scan.stops == 0)
        self.asker.answer(.quitNow)
        await quit.question?.value
        #expect(quit.requested(bySystem: false) == .later, "terminating asks again, and the scan's tools end first")
        await quit.held?.value
        #expect(self.scan.stops == 1)
    }

    @Test
    func `logging out stops both a clean and the listings that still load`() async {
        self.scan.isScanTaskRunning = true
        let cleaning = FakeCleanStopping(Self.second())
        let quit = self.quit(during: cleaning)
        #expect(quit.requested(bySystem: true) == .later)
        #expect(cleaning.asked == [.stop])
        cleaning.end()
        await quit.held?.value
        #expect(self.scan.stops == 1)
    }

    @Test
    func `Cancel lets the clean go on, and the app stays open`() async {
        let cleaning = FakeCleanStopping(Self.second())
        let quit = self.quit(during: cleaning)
        _ = quit.requested(bySystem: false)
        await Condition { self.asker.prompt != nil }.met()
        self.asker.answer(.cancel)
        await quit.question?.value
        #expect(cleaning.asked == [.quit, .goOn])
        #expect(!self.app.terminated)
    }

    @Test
    func `Quit Now quits though the clean still runs`() async {
        let cleaning = FakeCleanStopping(Self.second())
        let quit = self.quit(during: cleaning)
        _ = quit.requested(bySystem: false)
        await Condition { self.asker.prompt != nil }.met()
        self.asker.answer(.quitNow)
        await quit.question?.value
        #expect(cleaning.asked == [.quit, .stop])
        #expect(self.app.terminated)
        #expect(quit.requested(bySystem: false) == .now, "what terminating asks isn't asked about again")
    }

    @Test
    func `finishing stops after the item, and quits only once it has ended`() async {
        let cleaning = FakeCleanStopping(Self.second())
        let quit = self.quit(during: cleaning)
        _ = quit.requested(bySystem: false)
        await Condition { self.asker.prompt != nil }.met()
        self.asker.answer(.finishItem)
        await Condition { cleaning.asked == [.quit, .stop] }.met()
        #expect(!self.app.terminated)

        cleaning.end()
        await quit.question?.value
        #expect(self.app.terminated)
    }

    @Test
    func `asked again while the item finishes, the new answer counts`() async {
        let cleaning = FakeCleanStopping(Self.second())
        let quit = self.quit(during: cleaning)
        _ = quit.requested(bySystem: false)
        await Condition { self.asker.prompt != nil }.met()
        self.asker.answer(.finishItem)
        await Condition { cleaning.asked == [.quit, .stop] }.met()

        #expect(quit.requested(bySystem: false) == .stay)
        await Condition { self.asker.prompt != nil }.met()
        self.asker.answer(.cancel)
        await quit.question?.value
        #expect(cleaning.asked == [.quit, .stop, .quit, .goOn])
        cleaning.end()
        #expect(!self.app.terminated)
    }

    @Test
    func `a clean that ends while it asks takes the question back, and the app quits`() async {
        let cleaning = FakeCleanStopping(Self.second())
        let quit = self.quit(during: cleaning)
        _ = quit.requested(bySystem: false)
        await Condition { self.asker.prompt != nil }.met()
        cleaning.end()
        await quit.question?.value
        #expect(self.asker.prompt == nil)
        #expect(self.app.terminated)
    }

    @Test
    func `logging out asks nothing, starts no other item, and goes once the clean has ended`() async {
        let cleaning = FakeCleanStopping(Self.second())
        let quit = self.quit(during: cleaning)
        #expect(quit.requested(bySystem: true) == .later)
        #expect(cleaning.asked == [.stop])
        cleaning.end()
        await quit.held?.value
        #expect(self.asker.timesAsked == 0)
        #expect(self.app.resumedQuits == 1)
    }

    @Test
    func `logging out with the question open takes it back, and waits two seconds at most`() async {
        let cleaning = FakeCleanStopping(Self.second())
        let quit = self.quit(during: cleaning)
        _ = quit.requested(bySystem: false)
        await Condition { self.asker.prompt != nil }.met()
        #expect(quit.requested(bySystem: true) == .later)
        await Condition { self.app.resumedQuits == 1 }.met()
        #expect(self.asker.prompt == nil)
        #expect(!self.app.terminated, "the quit held back is the one that goes ahead")
    }

    @Test
    func `logging out before the question has opened never opens it`() async {
        let cleaning = FakeCleanStopping(Self.second())
        let quit = self.quit(during: cleaning)
        #expect(quit.requested(bySystem: false) == .stay)
        #expect(quit.requested(bySystem: true) == .later)
        #expect(quit.requested(bySystem: false) == .later, "asked again, the quit held back still goes ahead")
        cleaning.end()
        await quit.held?.value
        self.asker.takeBack()
        await quit.question?.value
        #expect(self.asker.timesAsked == 0)
        #expect(self.app.resumedQuits == 1)
        #expect(!self.app.terminated)
    }

    @Test
    func `right after a clean, the app goes once what it took is written down`() async {
        self.record.isWritingRecord = true
        let quit = self.quit(during: FakeCleanStopping(isCleaning: false))
        #expect(quit.requested(bySystem: false) == .later)
        #expect(self.asker.timesAsked == 0)
        self.record.isWritingRecord = false
        await quit.held?.value
        #expect(self.app.resumedQuits == 1)
        #expect(self.scan.stops == 0)
    }

    @Test(arguments: [false, true])
    func `a record that is slow to write holds quitting back for two seconds at most`(bySystem: Bool) async {
        self.record.isWritingRecord = true
        let cleaning = FakeCleanStopping(Self.second(), isCleaning: bySystem)
        let quit = self.quit(during: cleaning)
        let asked = ContinuousClock.now
        #expect(quit.requested(bySystem: bySystem) == .later)
        cleaning.end()
        await Condition { self.app.resumedQuits == 1 }.met()
        #expect(ContinuousClock.now - asked >= .seconds(2))
    }

    @Test
    func `a Put Back is waited for without a question`() async {
        let cleaning = FakeCleanStopping(nil)
        let quit = self.quit(during: cleaning)
        #expect(quit.requested(bySystem: false) == .later)
        cleaning.end()
        await quit.held?.value
        #expect(self.asker.timesAsked == 0)
        #expect(self.app.resumedQuits == 1)
    }
}
