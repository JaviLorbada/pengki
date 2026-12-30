import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat
import PengkiKit
import Testing
@testable import PengkiApp

/// The folders that just changed, where the others are: in the inspector's
/// Folders list, to tick, and on the row when it has nothing else.
@MainActor
@Suite("Folders that just changed")
struct RecentFoldersViewTests {
    private let app = FakeApp().app()
    private let builds = RecentBuilds()
    private let size = SizeText.of(kilobytes: 1024)

    private func inspector(_ result: ItemResult) -> AccessibilityTree {
        self.app.showResults([result])
        self.app.scan.tick(now: self.builds.now)
        return AccessibilityTree(ItemInspectorView().environment(models: self.app), width: 320, height: 1400)
    }

    @Test(arguments: [0, 3072] as [Int64])
    func `one is listed with the others, unticked; pressing ticks it, and its Clean asks`(settled: Int64) async throws {
        let tree = self.inspector(self.builds.result(settled: settled))
        #expect(tree.all.contains { $0.role == "AXHeading" && $0.label == "Folders" })
        let line = try #require(tree.all.first { $0.label == "fix-login" })
        #expect(line.value.hasPrefix("\(self.size), changed \(self.builds.ago), "))
        #expect(line.value.hasSuffix(", not marked"))
        #expect(tree.all.contains { $0.value.hasPrefix("A folder that changed in the 2 hours before the scan") })
        #expect(tree.all.contains { $0.label == "Clean .build folders" } == (settled > 0))

        line.press()
        #expect(self.app.marks.markedParts(of: .swiftpmBuilds) == [.folder(self.builds.recent)])
        let button = try #require(tree.all.first { $0.label == "Clean 1 folder, \(self.size)" })
        button.press()
        await Condition { self.app.cleaning.pendingClean != nil }.met()
        let question = try #require(self.app.cleaning.pendingClean)
        // How long ago is by the clock, which the app sets each half minute.
        #expect(question.recentNote.hasPrefix("It changed "))
        #expect(question.recentNote.hasSuffix(", so something may be building in it."))
    }

    @Test
    func `it isn't summed with the smaller ones, which count`() {
        var sizes = [self.builds.settled: 9000 as Int64]
        for number in 1...7 {
            sizes["/w/Kite\(number)/.build"] = 2000
        }
        let tree = self.inspector(ItemResult(
            item: .swiftpmBuilds,
            paths: sizes.keys.sorted(),
            kilobytes: 23000,
            location: "",
            folderKilobytes: sizes,
            worktrees: [self.builds.recent: "fix-login"],
            uncounted: self.builds.result().uncounted,
        ))
        #expect(tree.all.contains { $0.label == "fix-login" })
        #expect(tree.all.first { $0.label == "3 more folders" }?.value == SizeText.of(kilobytes: 6000))
    }

    @Test
    func `without one, the list says nothing of it`() {
        var result = self.builds.result()
        result = result.removing([.folder(self.builds.recent)])
        #expect(!self.inspector(result).all.contains { $0.value.hasPrefix("A folder that changed") })
    }
}
