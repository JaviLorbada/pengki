import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("The biggest things' words")
struct BigThingWordsTests {
    private func thing(frees: Int64, detail: String?, lastUse: String?) -> BigThing {
        BigThing(
            place: .worktree(path: "/w/atlas"),
            name: "atlas",
            detail: detail,
            kilobytes: 2_097_152,
            freedKilobytes: frees,
            lastUse: lastUse,
            recency: nil,
            status: .neutral,
        )
    }

    @Test
    func `VoiceOver reads what a row shows, and nothing for what isn't known`() {
        #expect(
            self.thing(frees: 0, detail: "15 changes", lastUse: "38 days unchanged").accessibilityLabel
                == "atlas, 15 changes, 38 days unchanged, 2.1 GB, on Worktrees",
        )
        #expect(self.thing(frees: 0, detail: nil, lastUse: nil).accessibilityLabel == "atlas, 2.1 GB, on Worktrees")
    }

    @Test
    func `one no other screen lists says what it is and where, and opens in Finder`() {
        let kite = LargeThing(
            path: "/h/Games/Kite.app",
            kind: .app,
            kilobytes: 2_097_152,
            lastModified: Date(timeIntervalSince1970: 0),
        )
        let thing = BigThing(FoundThing(thing: kite), home: "/h", now: Date(timeIntervalSince1970: 3 * 86400))
        #expect(thing.accessibilityLabel == "Kite, Games, changed 3 days ago, 2.1 GB, App")
        #expect(thing.openTitle == "Reveal in Finder")
        #expect(self.thing(frees: 0, detail: nil, lastUse: nil).openTitle == "Show in Worktrees")
    }

    @Test
    func `the inspector says when there is something to lose, and always that nothing goes from the list`() {
        let losing = self.thing(frees: 0, detail: nil, lastUse: nil).whatHappens
        let free = self.thing(frees: 2_097_152, detail: nil, lastUse: nil).whatHappens
        #expect(losing.contains("what you would lose"))
        #expect(!free.contains("lose"))
        #expect([losing, free].allSatisfy { $0.hasSuffix("Nothing is removed from this list.") })
    }
}
