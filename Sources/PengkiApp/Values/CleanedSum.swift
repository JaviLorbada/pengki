import PengkiKit

/// How much was cleaned over some days, less what was put back since.
struct CleanedSum: Equatable {
    /// What is known of it.
    let kilobytes: Int64
    /// What is known of what was put back, which `kilobytes` leaves out.
    let putBack: Int64
    let cleans: Int
    /// How many of the cleans took more than they say, or nobody knows how much.
    let unsure: Int
    /// Whether some of it went to the Trash and wasn't put back. The record
    /// can't tell whether the Trash was emptied since.
    let wentToTrash: Bool

    /// Of the lines that count on one day.
    init(_ lines: [CleanedLine]) {
        let cleans = lines.filter { $0.putBack == nil }
        // Less than nothing when the clean of a Put Back can't be read.
        self.kilobytes = max(0, lines.compactMap(\.change).reduce(0, +))
        self.putBack = lines.filter { $0.putBack != nil }.compactMap(\.kilobytes).reduce(0, +)
        self.cleans = cleans.count
        self.unsure = cleans.count { $0.atLeast || $0.kilobytes == nil }
        let trashed = lines.filter { $0.to == .trash }
        self.wentToTrash = trashed.contains { $0.kilobytes == nil } || trashed.compactMap(\.change).reduce(0, +) > 0
    }

    /// Of several days, or caches.
    init(_ sums: [CleanedSum]) {
        self.kilobytes = sums.map(\.kilobytes).reduce(0, +)
        self.putBack = sums.map(\.putBack).reduce(0, +)
        self.cleans = sums.map(\.cleans).reduce(0, +)
        self.unsure = sums.map(\.unsure).reduce(0, +)
        self.wentToTrash = sums.contains(where: \.wentToTrash)
    }

    /// Whether nothing was cleaned, or all of it was put back.
    var isNothing: Bool {
        self.kilobytes == 0 && self.unsure == 0
    }

    /// No surer than the record is: "1.2 GB", "At least 1.2 GB", "Unknown" or
    /// "Nothing", and "About 1.2 GB" with entries `missing` from the record.
    func text(missing: Int = 0) -> String {
        let size = SizeText.of(kilobytes: self.kilobytes)
        guard missing + self.unsure == 0 else {
            return self.kilobytes > 0 ? "\(missing > 0 ? "About" : "At least") \(size)" : "Unknown"
        }

        return self.isNothing ? "Nothing" : size
    }
}
