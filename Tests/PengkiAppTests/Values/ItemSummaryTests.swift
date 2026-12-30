import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Item summary")
struct ItemSummaryTests {
    @Test(arguments: Item.allCases)
    func `an item's line is two sentences, what it is and what comes after a clean`(item: Item) {
        #expect(item.summary.hasSuffix("."))
        #expect(item.summary.components(separatedBy: ". ").count == 2)
    }

    @Test
    func `no two items say the same`() {
        #expect(Set(Item.allCases.map(\.summary)).count == Item.allCases.count)
    }

    /// The line and the inspector must not disagree about what cleaning costs.
    @Test(arguments: Item.allCases.filter { $0.cleaningCost == .nothing })
    func `what leaves nothing to redo says so`(item: Item) {
        #expect(item.summary.hasSuffix(" \(CleaningCost.nothing.line)."))
    }
}
