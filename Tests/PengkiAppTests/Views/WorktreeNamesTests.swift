import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// No name is cut on the Worktrees screen: it takes the lines it needs.
@MainActor
@Suite("Long names of worktrees")
struct WorktreeNamesTests {
    /// Too long for one line in any of these windows.
    private let project = "customer-portal-next-generation-redesign-for-everyone-and-for-every-team-that-ever-wanted-"
        + "a-portal-of-its-own-in-the-first-place"
    private let app: AppCoordinator
    private let worktree: GitWorktree

    nonisolated static let windows: [CGFloat] = [WindowLayout.minimumWidth, 720, 1280]

    init() {
        self.worktree = GitWorktree(named: "fix", repository: "/Users/someone/Code/\(self.project)")
        self.app = FakeApp().app(extras: sampleExtras.replacing(worktrees: sampleWorktrees + [self.worktree]))
        self.app.window.show(.worktrees)
    }

    /// The whole window, as wide as `width`.
    private func window(width: CGFloat) -> AccessibilityTree {
        AccessibilityTree(ContentView().environment(models: self.app), width: width, height: 1000)
    }

    /// How tall the project's name is over its list, on as many lines as it takes in `width`.
    private func nameHeight(width: CGFloat) -> CGFloat {
        NSHostingController(rootView: Text(BreakableName(self.project).text).font(.headline.weight(.bold)))
            .sizeThatFits(in: CGSize(width: width, height: 10000))
            .height
    }

    @Test(arguments: windows)
    func `a project's name is whole over its list, with its note under it`(width: CGFloat) throws {
        let headings = self.window(width: width).all.filter { $0.label.contains(" worktree") }
        let long = try #require(headings.first { $0.label.hasPrefix("\(self.project), 1 worktree, ") }).frame
        let short = try #require(headings.first { $0.label.hasPrefix("portfolio, ") }).frame
        #expect(self.nameHeight(width: long.width + 1) > short.height, "it needs more than a line")
        #expect(long.height >= self.nameHeight(width: long.width + 1) + 12, "\(long) at \(width)")
    }

    @Test(arguments: windows)
    func `the project shown alone is named whole, by the menu or over its list`(width: CGFloat) throws {
        self.app.worktrees.project = self.worktree.repository
        let window = self.window(width: width)
        #expect(window.all.contains { $0.role == "AXMenuButton" && $0.title == self.project })
        let heading = try #require(window.all.first { $0.label.hasPrefix("\(self.project), 1 worktree, ") }).frame
        #expect(heading.height >= self.nameHeight(width: heading.width + 1) + 12, "\(heading) at \(width)")
    }

    /// In the header's own width, also less the window's controls.
    @Test(arguments: [WindowLayout.centerMinimumWidth, 570, 704, 1016], [false, true])
    func `the list names the project unless the menu has the room for its whole name`(
        width: CGFloat,
        sidebarHidden: Bool,
    ) throws {
        let inset = sidebarHidden ? CenterHeaderView.insetWithoutSidebar : 0
        for name in ["web", "customer-portal", "customer-portal-next-generation", self.project] {
            let worktree = GitWorktree(named: "fix", repository: "/Users/someone/Code/\(name)")
            let app = FakeApp().app(extras: sampleExtras.replacing(worktrees: sampleWorktrees + [worktree]))
            app.window.show(.worktrees)
            app.worktrees.project = worktree.repository
            let header = CenterHeaderView(title: "Worktrees", subtitle: "", sidebarHidden: sidebarHidden)
            let menu = try #require(AccessibilityTree(header.environment(models: app), width: width, height: 64)
                .all
                .first { $0.role == "AXMenuButton" })
            #expect(menu.title == name)
            let list = WorktreesContentView()
                .environment(models: app)
                .environment(\.cardWidth, WindowLayout.cardWidth(forCenterWidth: width))
                .environment(\.headerInset, inset)
            let heading = AccessibilityTree(list, width: width, height: 300)
                .all
                .first { $0.label.hasPrefix("\(name), 1 worktree, ") }
            // A symbol's menu is 48 points wide, and the narrowest name's is wider.
            let isWhole = menu.frame.width > 48 && menu.frame.width >= ProjectMenuName(name).width - 1
            #expect((heading == nil) == isWhole, "\(name) at \(width)")
        }
    }
}
