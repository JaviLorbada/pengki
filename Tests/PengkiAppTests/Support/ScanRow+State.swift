import PengkiKit
@testable import PengkiApp

extension ScanRow {
    /// A row for `item` in `state`: measured at `kilobytes`, or with that much
    /// from the last scan when it hasn't been measured; `takenWhole` when a
    /// clean took it whole.
    init(_ item: Item, _ state: State, kilobytes: Int64, previous: Int64? = nil, takenWhole: Bool = false) {
        self.init(item: item)
        self.state = state
        self.share = takenWhole ? CleanShare(before: kilobytes, taking: kilobytes) : nil
        let result = { (kilobytes: Int64) in
            ItemResult(
                item: item,
                paths: kilobytes > 0 ? ["/\(item.rawValue)"] : [],
                kilobytes: kilobytes,
                location: "",
            )
        }
        switch state {
        case .measured,
             .cleaning,
             .cleaned:
            self.result = result(kilobytes)
        case .measuring:
            self.progressBytes = kilobytes * 1024
        case .waiting,
             .notMeasured:
            break
        }
        self.previous = previous.map(result)
    }
}
