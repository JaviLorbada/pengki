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
}
