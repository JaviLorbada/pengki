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

    private func drawn(_ row: ScanRow, width: CGFloat) throws -> DrawnRow {
        try DrawnRow(
            ItemRowView(
                row: row,
                largest: 9_000_000,
                marked: false,
                canClean: true,
                contrast: ChartContrast(.standard),
                showsBar: ItemsCardView.showsBar(forWidth: width),
            ) {},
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
}
