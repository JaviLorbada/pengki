import PengkiKit
import Testing
@testable import PengkiApp

/// A clean the menu bar panel asked for, once it ran.
@MainActor
@Suite("Cleaning from the menu bar panel")
struct CleaningModelPanelTests {
    private func clean(_ items: [Item], of rows: FakeScanRows) async -> CleaningModel {
        let cleaning = CleaningModel(scan: rows, marks: FakeMarking(), apps: FakeRunningApps(), moveToTrash: true)
        await cleaning.requestClean(items)
        await Condition { rows.cleansBegun == 1 && !rows.isCleaning }.met()
        return cleaning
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
}
