/// An arrow key's move in a screen's list: to the row above or below, as in
/// a table, staying on the first or last row rather than wrapping round.
enum RowMove {
    case up
    case down

    /// The row the move lands on from the one with `id`. With none of them
    /// selected, Down lands on the first row and Up on the last.
    func row<Row: Identifiable>(in rows: [Row], from id: Row.ID?) -> Row? {
        guard let index = rows.firstIndex(where: { $0.id == id }) else {
            return self == .down ? rows.first : rows.last
        }

        let next = self == .down ? rows.index(after: index) : rows.index(before: index)
        return rows.indices.contains(next) ? rows[next] : rows[index]
    }
}
