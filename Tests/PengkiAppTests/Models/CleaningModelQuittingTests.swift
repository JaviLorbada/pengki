import PengkiKit
import Synchronization
import Testing
@testable import PengkiApp

/// A clean that quitting stops after the item it is on.
@MainActor
@Suite("Cleaning, while quitting")
struct CleaningModelQuittingTests {
    /// Cleans three items, with `during` on the model as each goes.
    private func clean(
        failing: Set<String> = [],
        during: @escaping @MainActor (CleaningModel, Item) async -> Void,
    ) async -> (cleaning: CleaningModel, rows: FakeScanRows) {
        let model = Mutex<CleaningModel?>(nil)
        let results = [Item.derivedData, .npmCache, .toolCaches].map { ItemResult($0, kilobytes: 64) }
        let rows = FakeScanRows(results, cleaner: FakeCleaner(failing: failing) { item in
            if let cleaning = model.withLock({ $0 }) {
                await during(cleaning, item)
            }
        })
        let cleaning = CleaningModel(scan: rows, marks: FakeMarking(), apps: FakeRunningApps(), moveToTrash: true)
        model.withLock { $0 = cleaning }
        await cleaning.requestClean(results.map(\.item))
        await Condition { rows.cleansBegun == 1 && !rows.isCleaning }.met()
        return (cleaning, rows)
    }

    @Test
    func `it says which item it is on, and nothing once it ends`() async {
        var told: [CleanProgress?] = []
        let (cleaning, _) = await self.clean { cleaning, _ in told.append(cleaning.progress) }
        #expect(told == [
            CleanProgress(item: .derivedData, number: 1, count: 3),
            CleanProgress(item: .npmCache, number: 2, count: 3),
            CleanProgress(item: .toolCaches, number: 3, count: 3),
        ])
        #expect(cleaning.progress == nil)
    }

    @Test
    func `stopped after an item, that one goes to its end and no other starts`() async {
        let (_, rows) = await self.clean { cleaning, _ in cleaning.stopAfterItem() }
        #expect(rows.cleaner.cleaned == [.derivedData])
        #expect(rows.rows[.derivedData]?.state == .cleaned)
        #expect(rows.rows[.npmCache]?.state == .measured)
    }

    @Test
    func `Quit Now starts no other item while a scan that is slow to stop holds the app back`() async {
        let scan = FakeScanStopping()
        scan.isScanTaskRunning = true
        scan.neverEnds = true
        let asker = FakeQuitAsker()
        let app = FakeActivator()
        var held: Task<Void, Never>?
        let (cleaning, rows) = await self.clean { cleaning, item in
            guard item == .derivedData else {
                return
            }

            let quit = QuitModel(
                scan: scan,
                cleaning: cleaning,
                record: FakeRecordWriting(),
                asker: asker,
                app: app,
            )
            #expect(quit.requested(bySystem: false) == .stay)
            await Condition { asker.prompt != nil }.met()
            asker.answer(.quitNow)
            await quit.question?.value
            #expect(app.terminated, "it doesn't wait for the item")
            #expect(quit.requested(bySystem: false) == .later, "the scan's tools end first")
            held = quit.held
        }
        #expect(rows.cleaner.cleaned == [.derivedData])
        #expect(rows.rows[.npmCache]?.state == .measured)
        #expect(rows.rows[.toolCaches]?.state == .measured)
        #expect(cleaning.totals.trashedKilobytes + cleaning.totals.deletedKilobytes == 64, "only what went is counted")
        #expect(cleaning.cleanNotice == nil)
        scan.neverEnds = false
        await held?.value
    }

    @Test
    func `asked again while the item finishes, still no other starts`() async {
        let (_, rows) = await self.clean { cleaning, _ in
            cleaning.stopAfterItem()
            cleaning.quitAsked()
        }
        #expect(rows.cleaner.cleaned == [.derivedData])
    }

    @Test
    func `a clean that ends while quitting is asked about shows no notice over the window`() async {
        let left = await self.clean(failing: ["/Users/someone/npm-cache"]) { _, _ in }
        #expect(left.cleaning.cleanNotice != nil)
        let quitting = await self.clean(failing: ["/Users/someone/npm-cache"]) { cleaning, _ in cleaning.quitAsked() }
        #expect(quitting.cleaning.cleanNotice == nil)
    }

    @Test
    func `when quitting is cancelled, the rest goes too`() async {
        let (_, rows) = await self.clean { cleaning, item in
            if item == .derivedData {
                cleaning.stopAfterItem()
                cleaning.quitCancelled()
            }
        }
        #expect(rows.cleaner.cleaned.count == 3)
    }

    @Test
    func `should the app stay open after all, the next clean takes every item`() async {
        let (cleaning, rows) = await self.clean { cleaning, item in
            if item == .derivedData {
                cleaning.stopAfterItem()
            }
        }
        await cleaning.requestClean([.npmCache, .toolCaches])
        await Condition { rows.cleansBegun == 2 && !rows.isCleaning }.met()
        #expect(rows.cleaner.cleaned.count == 3)
    }
}
