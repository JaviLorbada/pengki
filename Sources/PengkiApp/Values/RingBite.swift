import PengkiKit

/// An item's segment of the overview's outer ring while a clean eats it, or
/// the start of it when only parts go: where it sits and how far the clean
/// has got. The clean takes it bite by bite from its start, the first as it
/// starts and the last once it has taken the item; `BiteShape` lays the
/// bites out in points.
struct RingBite: Identifiable, Bitten {
    let item: Item
    /// Where what goes starts and ends, as shares of the ring clockwise from the top.
    let start: Double
    let end: Double
    /// Where the item's whole segment ends: past `end` when only parts go.
    let itemEnd: Double
    let eaten: Double
    /// The rim between two bites, in the ring's thickness.
    private let spacing = 1.15

    init(item: Item, start: Double, end: Double, itemEnd: Double? = nil, eaten: Double) {
        self.item = item
        self.start = start
        self.end = end
        self.itemEnd = itemEnd ?? end
        self.eaten = eaten
    }

    /// Whether the rest of the segment stays, drawn by the chart: the last
    /// bite leaves its tooth marks on it instead of taking all that is left.
    var isPart: Bool {
        self.end < self.itemEnd
    }

    var id: Item {
        self.item
    }

    /// The same segment, eaten as far as `eaten`.
    func eating(_ eaten: Double) -> RingBite {
        RingBite(item: self.item, start: self.start, end: self.end, itemEnd: self.itemEnd, eaten: eaten)
    }

    /// The bites the whole segment takes, in a ring whose hole is
    /// `innerRatio` of it across: one for every stretch of rim.
    func count(innerRatio: Double) -> Int {
        let rim = (self.end - self.start) * 2 * .pi / (1 - innerRatio)
        return max(1, Int((rim / self.spacing).rounded()))
    }

    /// The bites the clean has got to, in such a ring.
    func taken(innerRatio: Double) -> Int {
        self.taken(of: self.count(innerRatio: innerRatio))
    }
}
