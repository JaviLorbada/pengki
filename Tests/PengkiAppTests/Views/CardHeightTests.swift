import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// A card is as tall as its rows, and as wide as it is given.
@MainActor
@Suite("Cards as tall as their rows")
struct CardHeightTests {
    private func app(names: [String]) -> AppCoordinator {
        let app = FakeApp().app(extras: Extras(worktrees: names.map { GitWorktree(named: $0) }))
        app.window.show(.worktrees)
        return app
    }

    private func size(_ app: AppCoordinator, card width: CGFloat, given: CGFloat? = nil) -> CGSize {
        let card = WorktreesContentView().environment(models: app).environment(\.cardWidth, width)
        return NSHostingController(rootView: card)
            .sizeThatFits(in: CGSize(width: (given ?? width) + 44, height: 10000))
    }

    @Test
    func `a card with short names keeps its height, and a long one makes it taller`() {
        let one = self.size(self.app(names: ["web"]), card: 900).height
        let two = self.size(self.app(names: ["web", "api"]), card: 900).height
        #expect(two - one == 49)
        let long = Array(repeating: "customer-portal-next-generation", count: 6).joined(separator: "-")
        #expect(self.size(self.app(names: ["web", long]), card: 900).height > two + 10)
    }

    /// A space given to it that is taller or shorter than its rows.
    @Test(arguments: [60, 900])
    func `a row keeps its height whatever the card is given`(height: CGFloat) {
        // One with nothing to lose, and one with something.
        let worktrees = [GitWorktree(named: "web"), GitWorktree(named: "api", changes: 2)]
        let app = FakeApp().app(extras: Extras(worktrees: worktrees))
        app.window.show(.worktrees)
        let list = WorktreesContentView().environment(models: app).frame(height: height)
        let rows = AccessibilityTree(list, width: 460, height: 900).all.filter { $0.actions.contains("Select") }
        #expect(rows.count == 2)
        #expect(rows.allSatisfy { $0.frame.height == 48 }, "\(rows.map(\.frame.height))")
    }

    @Test
    func `the window tells its cards how wide they are, so a wide one shows the dates`() {
        // What it would lose comes before its date.
        let app = FakeApp().app(extras: Extras(worktrees: [GitWorktree(named: "web", changes: 2)]))
        app.window.show(.worktrees)
        let dates = { (width: CGFloat) in
            AccessibilityTree(ContentView().environment(models: app), width: width, height: 700)
                .all
                .filter { "\($0.label)\($0.value)".hasPrefix("committed ") }
        }
        #expect(dates(1280).count == 1)
        #expect(dates(720).isEmpty)
    }

    @Test
    func `a card laid out for a wide window still fits a narrow one`() {
        #expect(self.size(self.app(names: ["web"]), card: 900, given: 416).width <= 460)
    }

    @Test(arguments: [WindowLayout.centerMinimumWidth, 900])
    func `a card is as wide as its rows are told`(center: CGFloat) throws {
        let app = self.app(names: ["web"])
        let tree = AccessibilityTree(WorktreesContentView().environment(models: app), width: center, height: 300)
        let list = try #require(tree.all.first { $0.label == "Worktrees" && !$0.children.isEmpty })
        #expect(list.frame.width == WindowLayout.cardWidth(forCenterWidth: center))
    }
}
