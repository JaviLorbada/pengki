import PengkiKit

/// The rows of the menu bar panel. Their sizes add up to what is reclaimable.
struct PanelCaches {
    private let tally: Tally

    init(_ tally: Tally) {
        self.tally = tally
    }

    var rows: [PanelCache] {
        Family.allCases.map { family in
            PanelCache(family: family, kilobytes: self.kilobytes(of: family))
        }
    }

    private func kilobytes(of family: Family) -> Int64? {
        let kilobytes = self.tally.measuredKilobytes(of: family)
        let isUnknown = self.tally.rows.contains { $0.item.family == family && $0.shownResult?.sizeKnown == false }
        return kilobytes == 0 && isUnknown ? nil : kilobytes
    }
}
