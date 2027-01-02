import Foundation
import PengkiKit

/// A bar of the Cleaned screen's chart: a day, or a week of them. All the
/// days on show are one too, for the numbers over the chart.
struct CleanedBar: Equatable {
    let days: [CleanedDay]
    /// "Sunday 27 December" or "2 to 8 December".
    let dates: String
    /// What is written under it, as under one of a few: "Sun", "14 Dec" or
    /// "November".
    let label: String?
    /// What was cleaned of each cache; nil when nobody knows of any of its days.
    let caches: [CleanedGroup: CleanedSum]?

    init(_ days: [CleanedDay], dates: String, label: String? = nil) {
        self.days = days
        self.dates = dates
        self.label = label
        let known = days.compactMap(\.caches)
        self.caches = known.isEmpty
            ? nil
            : Dictionary(grouping: known.joined(), by: \.key)
                .mapValues { CleanedSum($0.map(\.value)) }
    }

    var sum: CleanedSum? {
        self.caches.map { CleanedSum(Array($0.values)) }
    }
}
