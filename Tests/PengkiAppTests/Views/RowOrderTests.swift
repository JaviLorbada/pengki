import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// A name is never cut: a row too narrow for it is taller instead.
@MainActor
@Suite("Long names in a row")
struct RowOrderTests {
    typealias Row = (list: String, height: CGFloat, row: @MainActor @Sendable (String) -> AnyView)

    private let long = "a-folder-name-that-goes-on-and-on-until-it-is-far-too-long-for-any-row"
    private let app = FakeApp().app()

    /// Flagged rows of every list, each with the name it is given, and how tall
    /// it is with a short one.
    nonisolated static let flagged: [Row] = [
        ("worktrees", 48, { name in
            var worktree = GitWorktree(named: name)
            worktree.lastCommit = Date(timeIntervalSince1970: 1_780_000_000)
            return AnyView(WorktreeRowView(worktree: worktree, isSelected: false))
        }),
        ("simulators", 40, { name in
            let simulator = Simulator(named: name, kilobytes: 9, daysAgo: 98)
            return AnyView(SimulatorRowView(simulator: simulator, largest: 1e9, staleDays: 30, isSelected: false) {})
        }),
        ("Android", 40, { name in
            let used = Date(timeIntervalSince1970: 1_740_000_000)
            let entry = AndroidEntry(kind: .emulator, path: "/a", title: name, kilobytes: 9, lastUsed: used)
            return AnyView(AndroidRowView(entry: entry, largest: 1e9))
        }),
        ("biggest things", 40, { name in
            let simulator = Simulator(named: name, kilobytes: 9, daysAgo: 98)
            let thing = BigThing(simulator, staleDays: 30, now: Date())
            return AnyView(BigThingRowView(thing: thing, fraction: 0, isSelected: false) {})
        }),
    ]

    /// From the narrowest a card gets to a wide window's, on both sides of
    /// where each column goes.
    nonisolated static let widths: [CGFloat] = [416, 424, 559, 560, 592, 659, 660, 664, 700, 769, 770, 900]

    private func height(_ row: some View, width: CGFloat) -> CGFloat {
        let view = row.environment(models: self.app).environment(\.extrasColumns, ExtrasColumns(width: width))
        return NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: 10000)).height
    }

    private func tree(_ row: some View, width: CGFloat, height: CGFloat = 200) -> AccessibilityTree {
        let view = row.environment(models: self.app).environment(\.extrasColumns, ExtrasColumns(width: width))
        return AccessibilityTree(view, width: width, height: height)
    }

    private func text(_ element: AccessibilityElement) -> String {
        element.label.isEmpty ? element.value : element.label
    }

    /// The name as drawn, read by VoiceOver as it is written.
    private func name(_ name: String, in tree: AccessibilityTree) throws -> CGRect {
        try #require(tree.all.first { $0.children.isEmpty && self.text($0) == name }).frame
    }

    /// How large a name is on as many lines as it takes in `width`.
    private func whole(_ name: String, width: CGFloat) -> CGSize {
        NSHostingController(rootView: Text(BreakableName(name).text).fontWeight(.medium))
            .sizeThatFits(in: CGSize(width: width, height: 10000))
    }

    @Test(arguments: flagged, widths)
    func `a long name is whole, and so are the flag's words`(_ flagged: Row, width: CGFloat) throws {
        let flag = { (element: AccessibilityElement) in
            self.text(element).wholeMatch(of: /\d+ days unused|committed \d+ days ago/) != nil
        }
        let short = self.tree(flagged.row("a"), width: width)
        let tree = self.tree(flagged.row(self.long), width: width)
        let name = try self.name(self.long, in: tree)
        let lines = self.whole(self.long, width: name.width + 1).height
        #expect(abs(name.height - lines) <= 1, "\(flagged.list): \(name.height) of \(lines) points")
        let whole = try #require(short.all.first(where: flag)).frame.width
        let beside = try #require(tree.all.first(where: flag)).frame
        #expect(abs(beside.width - whole) <= 0.5, "\(flagged.list): \(beside.width) of \(whole) points")
        #expect(!beside.intersects(name.insetBy(dx: 0, dy: 1)), "\(flagged.list): the flag is on the name")
    }

    @Test(arguments: flagged, widths)
    func `a row is taller only for a name that needs it`(_ flagged: Row, width: CGFloat) {
        #expect(self.height(flagged.row("web"), width: width) == flagged.height)
        let name = Array(repeating: self.long, count: 4).joined(separator: " ")
        #expect(self.height(flagged.row(name), width: width) > flagged.height + 16)
    }

    /// The columns are in the middle of the row, whatever its height. In the
    /// biggest things they are on the name's first line: `FirstLineTests`.
    @Test(arguments: flagged.filter { $0.list != "biggest things" }, [416, 600, 900])
    func `the size is in the middle of a tall row`(_ flagged: Row, width: CGFloat) throws {
        let name = "\(self.long) \(self.long)"
        let height = self.height(flagged.row(name), width: width)
        #expect(height > flagged.height)
        let tree = self.tree(flagged.row(name), width: width, height: height)
        let sizes = [9, 623_000].map { SizeText.of(kilobytes: $0) }
        let size = try #require(tree.all.first { sizes.contains(self.text($0)) })
        #expect(abs(size.frame.midY - tree.root.frame.midY) <= 1, "\(size.frame) in \(tree.root.frame)")
    }

    @Test(arguments: [416, 600, 900])
    func `what only a worktree has is whole beside a long name`(width: CGFloat) throws {
        let worktree = GitWorktree(named: self.long, changes: 3)
        let reason = try #require(worktree.loss)
        let tree = self.tree(WorktreeRowView(worktree: worktree, isSelected: false), width: width)
        let drawn = try self.name(reason, in: tree)
        let whole = NSHostingController(rootView: Text(reason).font(.caption))
            .sizeThatFits(in: CGSize(width: drawn.width + 1, height: 10000))
        #expect(abs(drawn.height - whole.height) <= 1)
        _ = try self.name(self.long, in: tree)
    }

    @Test
    func `an item's name is whole in the narrowest card, in a taller row`() {
        let row = { (item: Item) in
            ItemRowView(
                row: ScanRow(item, .measured, kilobytes: 9_000_000),
                largest: 9_000_000,
                marked: false,
                canClean: true,
                hasEarlierClean: false,
                contrast: ChartContrast(.standard),
                showsBar: false,
                clean: {},
                putBack: {},
            )
        }
        #expect(self.height(row(.npmCache), width: 416) == ItemsCardView.rowHeight - 1)
        #expect(self.height(row(.homebrew), width: 416) > ItemsCardView.rowHeight)
        #expect(self.height(row(.homebrew), width: 900) == ItemsCardView.rowHeight - 1)
    }

    @Test
    func `a detail shows enough of itself or nothing`() {
        for width in stride(from: CGFloat(180), through: 400, by: 20) {
            let row = RowWordsView(name: "web") {
                BadgeView(text: "98 days unused", status: .flagged).rowReason()
                RowDetailView(text: "Customer Portal Next Generation Redesign")
            }
            let texts = AccessibilityTree(row, width: width, height: 40).all
            let detail = texts.first { self.text($0).hasPrefix("Customer") }?.frame.width ?? 0
            #expect(detail == 0 || detail >= 60, "the detail has \(detail) of \(width)")
        }
    }
}
