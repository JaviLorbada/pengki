import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The lists' rows share their columns, whatever each has to say or to do.
@MainActor
@Suite("The rows' columns")
struct RowColumnsTests {
    private let app = FakeApp().app()

    /// A row with something to clean, then one in each other state.
    private let rows = [
        ScanRow(.homebrew, .measured, kilobytes: 9_000_000),
        ScanRow(.cocoapodsPods, .measured, kilobytes: 0),
        ScanRow(.npmCache, .waiting, kilobytes: 0, previous: 9_000_000),
        ScanRow(.npmCache, .measuring, kilobytes: 9_000_000),
        ScanRow(.npmCache, .notMeasured, kilobytes: 0),
        ScanRow(.npmCache, .cleaning, kilobytes: 9_000_000),
        ScanRow(.npmCache, .cleaned, kilobytes: 9_000_000),
    ]

    private func drawn(_ row: ScanRow, hasEarlierClean: Bool = false, width: CGFloat) throws -> DrawnRow {
        try DrawnRow(
            ItemRowView(
                row: row,
                largest: 9_000_000,
                marked: false,
                canClean: true,
                hasEarlierClean: hasEarlierClean,
                contrast: ChartContrast(.standard),
                showsBar: ItemsCardView.showsBar(forWidth: width),
                clean: {},
                putBack: {},
            ),
            in: self.app,
            width: width,
            height: ItemsCardView.rowHeight - 1,
        )
    }

    @Test(arguments: [620, 900])
    func `an item's bar is in the same column in every row, with nothing to clean too`(width: CGFloat) throws {
        let first = try self.drawn(self.rows[0], width: width).bar()
        for row in self.rows.dropFirst() {
            #expect(try self.drawn(row, width: width).bar() == first, "\(row.item), \(row.state)")
        }
    }

    @Test(arguments: [400, 900])
    func `with nothing to clean, the size leaves the button's column empty`(width: CGFloat) throws {
        let end = try self.drawn(self.rows[1], width: width).end()
        #expect(abs(end - (width - 14 - 84 - 12)) <= 1.5, "none ends at \(end)")
    }

    /// Rows of the listings with a button at their end.
    nonisolated static let listed: [(name: String, row: @MainActor @Sendable () -> AnyView)] = [
        ("worktree", { AnyView(WorktreeRowView(worktree: sampleWorktrees[2], isSelected: false)) }),
        ("runtime", { AnyView(RuntimeRowView(runtime: sampleExtras.runtimes[1], largest: 1)) }),
        ("xcode", { AnyView(XcodeRowView(xcode: sampleExtras.xcodes[0], largest: 1)) }),
        ("android", { AnyView(AndroidRowView(entry: sampleAndroid.platforms[0], largest: 1)) }),
        ("simulator", {
            let simulator = sampleSimulators[0]
            return AnyView(SimulatorRowView(simulator: simulator, largest: 1, staleDays: 30, isSelected: false) {})
        }),
    ]

    @Test(arguments: listed, [420, 600, 900])
    func `a listing's row ends where its card's title line does`(
        _ listed: (name: String, row: @MainActor @Sendable () -> AnyView),
        width: CGFloat,
    ) throws {
        let end = try DrawnRow(listed.row(), in: self.app, width: width).end()
        #expect(abs(end - (width - 14)) <= 1.5, "\(listed.name) ends at \(end)")
    }

    @Test(arguments: [400, 900])
    func `an item's row ends there too, with a button or with words`(width: CGFloat) throws {
        for row in self.rows where row.state != .measured || row.isLive {
            let end = try self.drawn(row, width: width).end()
            #expect(abs(end - (width - 14)) <= 1.5, "\(row.state) ends at \(end)")
        }
    }

    @Test(arguments: [620, 900])
    func `Put Back takes the button's place, and moves no column`(width: CGFloat) throws {
        for row in self.rows.prefix(2) {
            let drawn = try self.drawn(row, hasEarlierClean: true, width: width)
            #expect(try drawn.bar() == self.drawn(self.rows[0], width: width).bar(), "\(row.item)")
            #expect(try abs(drawn.end() - (width - 14)) <= 1.5, "\(row.item)")
        }
    }
}
