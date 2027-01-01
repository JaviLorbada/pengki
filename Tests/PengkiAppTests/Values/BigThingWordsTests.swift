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
    func `the inspector says where one that a screen lists can go, and when there is something to lose`() {
        let losing = self.thing(frees: 0, detail: nil, lastUse: nil).whatHappens
        let free = self.thing(frees: 2_097_152, detail: nil, lastUse: nil).whatHappens
        #expect(losing.contains("what you would lose"))
        #expect(!free.contains("lose"))
    }

    @Test
    func `one in the Trash says so, done, instead of when it changed`() {
        let trip = LargeThing(path: "/h/Movies/Trip.mov", kind: .video, kilobytes: 2_097_152, lastModified: Date())
        let thing = BigThing(FoundThing(thing: trip, isInTrash: true), home: "/h", now: Date())
        #expect(thing.accessibilityLabel == "Trip.mov, Movies, In Trash, 2.1 GB, Video")
        #expect(thing.lastUseStatus == .done && thing.status == .done)
        #expect(thing.pathInFinder == nil, "nothing is there")
        #expect(thing.kilobytes == thing.freedKilobytes, "it keeps its place in the list")
    }
}
