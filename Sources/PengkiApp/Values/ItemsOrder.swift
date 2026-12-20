import Foundation

/// How the Overview orders its items: largest first, or by when they were
/// last used, the longest unused first, as the likeliest to clean. The raw
/// values are what the preferences keep, so they stay as they are.
enum ItemsOrder: String, CaseIterable, Identifiable {
    case size
    case lastUse

    var id: Self {
        self
    }

    /// Its name in the Sort by picker.
    var title: String {
        switch self {
        case .size:
            "Size"
        case .lastUse:
            "Last Used"
        }
    }

    /// After the number of items: "largest first".
    var note: String {
        switch self {
        case .size:
            "largest first"
        case .lastUse:
            "longest unused first"
        }
    }

    /// `rows`, which come largest first, in this order. By last use, those
    /// with no date to go by come last; rows with the same date stay
    /// largest first.
    func sorted(_ rows: [ScanRow], lastTouched: (ScanRow) -> Date?) -> [ScanRow] {
        switch self {
        case .size:
            return rows
        case .lastUse:
            let touched = rows.map { (row: $0, date: lastTouched($0)) }
            let dated = touched.compactMap { entry in
                entry.date.map { (row: entry.row, date: $0) }
            }
            return dated.sorted { $0.date < $1.date }.map(\.row) + touched.filter { $0.date == nil }.map(\.row)
        }
    }
}
