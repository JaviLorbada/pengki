import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Recent note")
struct RecentNoteTests {
    private let builds = RecentBuilds()

    private func note(_ parts: [ItemPart], of result: ItemResult) -> String {
        RecentNote(parts, of: result, now: self.builds.now).text
    }

    @Test
    func `it says when the folder changed and that a build may be in it, by name beside others`() {
        let result = self.builds.result()
        #expect(self.note([.folder(self.builds.recent)], of: result)
            == "It changed \(self.builds.ago), so something may be building in it.")
        #expect(self.note([.folder(self.builds.settled), .folder(self.builds.recent)], of: result)
            == "fix-login/.build changed \(self.builds.ago), so something may be building in it.")
        #expect(self.note([.folder(self.builds.settled)], of: result).isEmpty)
    }

    @Test
    func `of several it gives the count and the last one to change`() {
        let paths = ["/h/one/.build", "/h/two/.build"]
        let result = ItemResult(
            item: .swiftpmBuilds,
            paths: [],
            kilobytes: 0,
            location: "",
            worktrees: [paths[0]: "one", paths[1]: "two"],
            recent: [
                RecentFolder(path: paths[0], kilobytes: 1, lastChange: self.builds.now.addingTimeInterval(-3600)),
                RecentFolder(path: paths[1], kilobytes: 1, lastChange: self.builds.lastChange),
            ],
        )
        #expect(self.note(paths.map { .folder($0) }, of: result) == "2 of the folders changed lately, "
            + "two/.build \(self.builds.ago), so something may be building in them.")
    }
}
