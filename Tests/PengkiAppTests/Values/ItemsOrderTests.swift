import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Items order")
struct ItemsOrderTests {
    /// Largest first, as the tally gives them.
    private let rows = [
        ScanRow(.derivedData, .measured, kilobytes: 256),
        ScanRow(.homebrew, .measured, kilobytes: 200),
        ScanRow(.nodeModules, .measured, kilobytes: 192),
        ScanRow(.swiftpmBuilds, .measured, kilobytes: 64),
        ScanRow(.npmCache, .measured, kilobytes: 32),
        ScanRow(.toolCaches, .measured, kilobytes: 16),
    ]
    private let now = Date(timeIntervalSince1970: 1_793_000_000)

    private func daysAgo(_ days: Double) -> Date {
        self.now.addingTimeInterval(-days * 24 * 3600)
    }

    @Test
    func `the picker names each order, and the preferences keep a name that stays`() {
        #expect(ItemsOrder.allCases.map(\.title) == ["Size", "Last Used"])
        #expect(ItemsOrder.allCases.map(\.rawValue) == ["size", "lastUse"])
    }

    @Test
    func `by size, the rows stay largest first`() {
        let sorted = ItemsOrder.size.sorted(self.rows) { _ in self.now }
        #expect(sorted.map(\.item) == self.rows.map(\.item))
    }

    @Test
    func `by last use, the longest unused come first, and those without a date last, largest first`() {
        let touched: [Item: Date] = [
            .derivedData: self.now,
            .nodeModules: self.daysAgo(90),
            .swiftpmBuilds: self.daysAgo(7),
            .npmCache: self.daysAgo(90),
        ]
        let sorted = ItemsOrder.lastUse.sorted(self.rows) { touched[$0.item] }
        // node_modules and npm's cache changed the same day: the bigger first.
        #expect(sorted.map(\.item) == [.nodeModules, .npmCache, .swiftpmBuilds, .derivedData, .homebrew, .toolCaches])
    }
}
