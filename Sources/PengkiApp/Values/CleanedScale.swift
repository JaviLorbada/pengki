import Foundation

/// The amounts beside the Cleaned chart's two lines: at the top the first
/// round step that holds the tallest bar, and halfway up half of it, which is
/// round too.
struct CleanedScale: Equatable {
    /// In bytes.
    let top: Int64

    init(holding bytes: Int64) {
        let tens: [Int64] = [10, 12, 16, 20, 30, 40, 60, 80]
        let steps = [1, 2, 4, 6, 8] + tens + tens.map { $0 * 10 }
        // Megabytes, then gigabytes, and so on.
        let units = sequence(first: Int64(1_000_000)) { $0 * 1000 }
        self.top = units.lazy
            .flatMap { unit in steps.lazy.map { unit * $0 } }
            // From 2 MB, so half of it is a whole one.
            .first { $0 >= max(bytes, 2_000_000) } ?? bytes
    }

    /// "20 GB" and "10 GB", from the top.
    var amounts: [String] {
        [self.top, self.top / 2].map { $0.formatted(.byteCount(style: .file)) }
    }
}
