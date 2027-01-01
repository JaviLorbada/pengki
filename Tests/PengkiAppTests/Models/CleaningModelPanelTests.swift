import PengkiKit
import Testing
@testable import PengkiApp

/// A clean from the menu bar panel, which asks nothing.
@MainActor
@Suite("Cleaning from the menu bar panel")
struct CleaningModelPanelTests {
    private func clean(_ items: [Item], of rows: FakeScanRows) async -> CleaningModel {
        let cleaning = CleaningModel(scan: rows, marks: FakeMarking(), apps: FakeRunningApps(), moveToTrash: true)
        await cleaning.trash(items)
        return cleaning
    }

    @Test
    func `the window stays still while it runs, and moves again once it is over`() async {
        let rows = FakeScanRows([ItemResult(.npmCache, kilobytes: 64), ItemResult(.toolCaches, kilobytes: 5)])
        let apps = FakeRunningApps()
        let cleaning = CleaningModel(scan: rows, marks: FakeMarking(), apps: apps, moveToTrash: true)
        var wasStill: [Bool] = []
        apps.onRefresh = { wasStill.append(cleaning.isCleaningForPanel) }

        await cleaning.trash([.npmCache])
        #expect(!wasStill.isEmpty && wasStill.allSatisfy(\.self))
        #expect(!cleaning.isCleaningForPanel)

        wasStill = []
        await cleaning.performClean([.toolCaches])
        #expect(!wasStill.contains(true), "its own clean moves")
    }

    @Test
    func `it goes to the Trash whatever the window's toggle says, less what would need a question`() async {
        let kept = KeptFolder(path: "/code/Ledger/.build", repository: "/code/Ledger/.build/Tool", kilobytes: 8)
        let rows = FakeScanRows([
            ItemResult(.npmCache, kilobytes: 64),
            ItemResult(.homebrew, kilobytes: 32),
            ItemResult(.simulators, kilobytes: 16),
            ItemResult(item: .swiftpmBuilds, paths: [kept.path], kilobytes: 8, location: "", kept: [kept]),
        ])
        let cleaning = CleaningModel(scan: rows, marks: FakeMarking(), apps: FakeRunningApps(), moveToTrash: false)

        await cleaning.trash([.npmCache, .homebrew, .simulators, .swiftpmBuilds])
        #expect(rows.cleaner.cleaned == [.npmCache])
        #expect(rows.rows[.npmCache]?.canPutBack == true)
        #expect(cleaning.trashedThisSession == 64)
        #expect(!cleaning.moveToTrash, "the window's own choice stays")
        #expect(cleaning.canAsk, "nothing to ask or say")
    }

    @Test
    func `Xcode opened since: its items stay, and the window has it to say`() async {
        let rows = FakeScanRows([ItemResult(.derivedData, kilobytes: 64), ItemResult(.npmCache, kilobytes: 32)])
        let apps = FakeRunningApps()
        apps.onRefresh = { apps.running = [.xcode] }
        let cleaning = CleaningModel(scan: rows, marks: FakeMarking(), apps: apps, moveToTrash: true)

        await cleaning.trash([.derivedData, .npmCache])
        #expect(rows.cleaner.cleaned == [.npmCache])
        #expect(cleaning.cleanNotice?.message.hasSuffix("Xcode is open.") == true)
        #expect(!cleaning.canAsk)
    }

    @Test
    func `what it moved comes back together, with what went of an item in part, and says how much that is`() async {
        let folders = ["/code/Atlas/.build", "/code/Borea/.build"]
        let builds = ItemResult(
            item: .swiftpmBuilds,
            paths: folders,
            kilobytes: 30,
            location: "",
            folderKilobytes: [folders[0]: 20, folders[1]: 10],
        )
        let rows = FakeScanRows(
            [ItemResult(.npmCache, kilobytes: 64), builds, ItemResult(.toolCaches, kilobytes: 5)],
            cleaner: FakeCleaner(failing: [folders[1]]),
        )
        let cleaning = await self.clean([.npmCache, .swiftpmBuilds], of: rows)
        #expect(cleaning.kilobytesInTrash(of: [.npmCache, .swiftpmBuilds, .toolCaches]) == 84)
        #expect(cleaning.kilobytesInTrash(of: [.toolCaches]) == nil)

        await cleaning.putBack([.npmCache, .swiftpmBuilds, .toolCaches])
        #expect(cleaning.kilobytesInTrash(of: [.npmCache, .swiftpmBuilds]) == nil)
        #expect(rows.rows.values.allSatisfy { $0.state == .measured })
        #expect(rows.rows[.swiftpmBuilds]?.kilobytes == 30)
        #expect(rows.cleaner.putBacks == 2, "nothing of the third went")
    }

    @Test
    func `one that can't come back doesn't hold up the next, and can be tried again`() async {
        let npm = ItemResult(.npmCache, kilobytes: 64)
        let rows = FakeScanRows(
            [npm, ItemResult(.toolCaches, kilobytes: 5)],
            cleaner: FakeCleaner(strays: Set(npm.paths)),
        )
        let cleaning = await self.clean([.npmCache, .toolCaches], of: rows)
        await cleaning.putBack([.npmCache, .toolCaches])
        #expect(rows.rows[.toolCaches]?.state == .measured)
        #expect(cleaning.kilobytesInTrash(of: [.npmCache, .toolCaches]) == 64)
        #expect(!cleaning.canAsk, "the window says what couldn't come")
    }

    @Test
    func `two that can't come back are both told, in one notice`() async throws {
        let results = [ItemResult(.npmCache, kilobytes: 64), ItemResult(.toolCaches, kilobytes: 5)]
        let paths = Set(results.flatMap(\.paths))
        let rows = FakeScanRows(results, cleaner: FakeCleaner(strays: paths))
        let cleaning = await self.clean([.npmCache, .toolCaches], of: rows)
        await cleaning.putBack([.npmCache, .toolCaches])
        let notice = try #require(cleaning.cleanNotice)
        #expect(!paths.isEmpty)
        for path in paths {
            #expect(notice.message.contains(rows.tilde(path)))
        }
    }

    @Test(arguments: [true, false])
    func `after a question it still goes to the Trash, whatever the window's toggle says`(quits: Bool) async throws {
        let kept = KeptFolder(path: "/code/Ledger/.build", repository: "/code/Ledger/.build/Tool", kilobytes: 8)
        let rows = FakeScanRows([
            ItemResult(.derivedData, kilobytes: 64),
            ItemResult(item: .swiftpmBuilds, paths: [kept.path], kilobytes: 8, location: "", kept: [kept]),
        ])
        let apps = FakeRunningApps([.xcode])
        let cleaning = CleaningModel(scan: rows, marks: FakeMarking(), apps: apps, moveToTrash: false)
        await cleaning.requestTrash([.derivedData, .swiftpmBuilds])
        let quit = try #require(cleaning.pendingClean)
        if quits {
            await cleaning.quitAppsAndClean(quit)
        } else {
            cleaning.cleanSkippingXcodeItems(quit)
        }
        await Condition { cleaning.pendingClean != nil }.met()
        let pending = try #require(cleaning.pendingClean)
        #expect(!pending.asksToQuit)
        let question = CleanQuestion(pending, moveToTrash: cleaning.movesToTrash(pending))
        #expect(question.title.hasPrefix("Clean "))
        #expect(!question.takesForGood)

        await cleaning.confirmClean(pending)
        #expect(rows.cleaner.cleaned == (quits ? [.derivedData, .swiftpmBuilds] : [.swiftpmBuilds]))
        #expect(cleaning.deletedThisSession == 0)
        #expect(cleaning.trashedThisSession == (quits ? 72 : 8))
        #expect(!cleaning.moveToTrash, "the window's own choice stays")
    }
}
