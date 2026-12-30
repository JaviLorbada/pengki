import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// No name is cut on the Worktrees screen: it takes the lines it needs.
@MainActor
@Suite("Long names of worktrees")
struct WorktreeNamesTests {
    private let branch = "someone/customer-portal-next-generation-redesign-with-a-second-look"
    /// Too long for one line in any of these windows.
    private let project = "customer-portal-next-generation-redesign-for-everyone-and-for-every-team-that-ever-wanted-"
        + "a-portal-of-its-own-in-the-first-place"
    private let app: AppCoordinator
    private let worktree: GitWorktree

    nonisolated static let windows: [CGFloat] = [WindowLayout.minimumWidth, 720, 1280]

    init() {
        self.worktree = GitWorktree(
            named: self.branch,
            changes: 15,
            commitsKept: false,
            repository: "/Users/someone/Code/\(self.project)",
        )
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
        let heading = try #require(window.all.first { $0.label == self.project && $0.role != "AXMenuButton" }).frame
        #expect(heading.height >= self.nameHeight(width: heading.width + 1) - 1, "\(heading) at \(width)")
    }

    /// In the header's own width, also less the window's controls.
    @Test(arguments: [WindowLayout.centerMinimumWidth, 570, 704, 1016], [false, true])
    func `the project shown is named whole, by the header's menu or over its list`(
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
                .first { $0.label == name }
            // A symbol's menu is 48 points wide, and the narrowest name's is wider.
            #expect((heading == nil) == (menu.frame.width > 48), "\(name) at \(width)")
            if heading == nil {
                #expect(menu.frame.width >= ProjectMenuName(name).width - 1, "\(name) at \(width)")
            }
        }
    }

    private func text(_ element: AccessibilityElement) -> String {
        element.label.isEmpty ? element.value : element.label
    }

    /// Whether `words` are drawn on as many lines as they take in their width.
    private func isWhole(_ words: String, in tree: AccessibilityTree, font: Font) throws -> Bool {
        let drawn = try #require(tree.all.first { $0.children.isEmpty && self.text($0) == words }).frame
        let whole = NSHostingController(rootView: Text(BreakableName(words).text).font(font))
            .sizeThatFits(in: CGSize(width: drawn.width + 1, height: 10000))
        return abs(drawn.height - whole.height) <= 1
    }

    private func list(width: CGFloat) -> AccessibilityTree {
        let screen = WorktreesContentView()
            .environment(models: self.app)
            .environment(\.cardWidth, WindowLayout.cardWidth(forCenterWidth: width))
        return AccessibilityTree(screen, width: width, height: 900)
    }

    @Test(arguments: [WindowLayout.centerMinimumWidth, 700, 900])
    func `a row has its whole branch, and all that would be lost`(width: CGFloat) throws {
        let list = self.list(width: width)
        #expect(try self.isWhole(self.branch, in: list, font: .body.weight(.medium)))
        #expect(try self.isWhole(#require(self.worktree.loss), in: list, font: .caption))
    }

    @Test
    func `the only project shown has its name alone over it, since the header says how much`() {
        let headings = { self.list(width: 900).all.map(\.label).filter { $0.hasPrefix(self.project) } }
        #expect(headings().first?.hasPrefix("\(self.project), 1 worktree, ") == true, "among others")
        self.app.worktrees.project = self.worktree.repository
        #expect(headings() == [self.project])
    }

    @Test
    func `the question has the whole name, however long`() throws {
        for loss in [WorktreeLoss(), WorktreeLoss(changedFiles: ["README"]), WorktreeLoss(mountedDisks: ["mnt"])] {
            #expect(WorktreeQuestion(worktree: self.worktree, loss: loss).title.contains(self.branch))
        }
        let question = WorktreeQuestion(worktree: self.worktree, loss: WorktreeLoss(changedFiles: ["README"]))
        let sheet = RemoveWorktreeSheetView(question: question).environment(models: self.app)
        let tree = AccessibilityTree(sheet, width: 460, height: 500)
        #expect(try self.isWhole(question.title, in: tree, font: .title3.weight(.semibold)))
    }
}
