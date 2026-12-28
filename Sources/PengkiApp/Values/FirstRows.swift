/// The first rows of a long list, and the rest it sums in one line. One the
/// person asked for is always among those shown, wherever it comes.
struct FirstRows<Row> {
    let shown: [Row]
    let rest: [Row]

    /// - Parameter limit: How many show; nil for all.
    init(_ rows: [Row], limit: Int?, always isAskedFor: (Row) -> Bool) {
        let first = limit ?? rows.count
        self.shown = rows.prefix(first) + rows.dropFirst(first).filter(isAskedFor)
        self.rest = rows.dropFirst(first).filter { !isAskedFor($0) }
    }
}
