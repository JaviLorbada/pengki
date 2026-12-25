import PengkiKit
import Testing
@testable import PengkiApp

/// Whether Xcode is open, asked between two items that need it closed.
@MainActor
@Suite("Cleaning, between two of Xcode's items")
struct CleaningModelXcodeTests {
    private let apps = FakeRunningApps()
    private let rows = FakeScanRows([
        ItemResult(.derivedData, kilobytes: 64),
        ItemResult(.compilationCache, kilobytes: 32),
    ])

    private var cleaning: CleaningModel {
        CleaningModel(scan: self.rows, marks: FakeMarking(), apps: self.apps, moveToTrash: true)
    }

    @Test
    func `Xcode opened while an item goes: the rest of its items are skipped`() async {
        self.apps.onRefresh = { [apps, rows] in
            if rows.cleaner.cleaned == [.derivedData] {
                apps.running = [.xcode]
            }
        }
        let cleaning = self.cleaning

        await cleaning.requestClean([.derivedData, .compilationCache])
        await Condition { cleaning.cleanNotice != nil }.met()
        #expect(self.rows.rows[.derivedData]?.state == .cleaned)
        #expect(self.rows.rows[.compilationCache]?.state == .measured)
        #expect(cleaning.cleanNotice?.message.hasSuffix("Xcode is open.") == true)
    }

    @Test
    func `it is asked before an item's end shows, so the next one starts with it`() async {
        var betweenItems = false
        self.apps.onRefresh = { [rows] in
            let states = rows.rows.values.map(\.state)
            betweenItems = betweenItems || (states.contains(.cleaned) && !states.contains(.cleaning))
        }

        await self.cleaning.requestClean([.derivedData, .compilationCache])
        await Condition { self.rows.rows[.compilationCache]?.state == .cleaned }.met()
        #expect(!betweenItems, "the window would draw the end, then the start")
    }
}
