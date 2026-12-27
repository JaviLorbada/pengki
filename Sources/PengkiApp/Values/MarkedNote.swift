import PengkiKit

/// The footer's words for what is ticked: what its Clean would take, and that
/// more is ticked in caches the list doesn't show, which stays.
struct MarkedNote {
    let text: String
    /// The same for a narrow window, where all of it wouldn't fit. The button
    /// has the size.
    let shortText: String
    let button: String

    /// - Parameters:
    ///   - rows: the ticked rows on show.
    ///   - elsewhere: how many are ticked in caches that aren't.
    init(_ rows: [ScanRow], elsewhere: Int) {
        let size = SizeText.of(kilobytes: rows.reduce(0) { $0 + $1.kilobytes })
        let here = rows.isEmpty ? "Nothing marked" : "\(rows.count) marked, \(size)"
        self.text = elsewhere == 0 ? here : "\(here) · \(elsewhere) in other caches"
        let few = rows.isEmpty ? "None marked" : "\(rows.count) marked"
        self.shortText = elsewhere == 0 ? here : "\(few) · \(elsewhere) elsewhere"
        self.button = rows.isEmpty ? "Clean marked" : "Clean \(size)"
    }
}
