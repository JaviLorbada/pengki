import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The names beside the ring and the blocks, each with a size as wide as they
/// come: a row is taller than the rest when its name takes two lines.
@MainActor
@Suite("Legend names")
struct LegendNamesTests {
    private let app = FakeApp().app()

    init() {
        self.app.showResults(Family.allCases.compactMap { family in
            // "130.5 GB": every digit is as wide.
            Item.allCases.first { $0.family == family }.map { ItemResult($0, kilobytes: 127_441_407) }
        })
    }

    /// Each cache's row, from the top.
    private func rows(in view: some View, width: CGFloat) -> [CGRect] {
        let tree = AccessibilityTree(view.environment(models: self.app), width: width, height: 260)
        return Family.allCases.compactMap { family in
            tree.all.first { $0.role == "AXButton" && $0.label.hasPrefix(family.name) && $0.frame.minX < 1 }?.frame
        }
    }

    private func legend(width: CGFloat) -> some View {
        FamilyLegendView(contrast: ChartContrast(.standard), width: width)
    }

    /// The chart's width in the narrowest center column, then on to a wide window's.
    @Test(arguments: [
        366, WindowLayout.centerMinimumWidth - 84, 400, 440, 460, 480, 500, 510, 514, 520, 540, 600, 700, 900,
    ])
    func `every name has one line beside the ring`(chart: CGFloat) {
        let width = RingChartView.legendWidth(forWidth: chart)
        let rows = self.rows(in: self.legend(width: width), width: width)
        #expect(rows.count == Family.allCases.count)
        #expect(Set(rows.map(\.height)).count == 1, "\(rows.map(\.height)) in \(width)")
        // As wide as the bar over them.
        #expect(rows.allSatisfy { abs($0.width - width) <= 1 })
    }

    @Test
    func `with no room for a line a long name takes two`() {
        let heights = self.rows(in: self.legend(width: 170), width: 170).map(\.height)
        #expect(heights.count { $0 > heights[0] } == 1, "\(heights)")
    }

    @Test
    func `every name has one line beside the blocks`() {
        let rows = self.rows(in: BlocksChartView(contrast: ChartContrast(.standard)), width: 376)
        #expect(rows.count == Family.allCases.count)
        #expect(Set(rows.map(\.height)).count == 1, "\(rows.map(\.height))")
        #expect(rows.allSatisfy { $0.width == BlocksChartView.legendWidth })
    }
}
