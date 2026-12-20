import PengkiKit

/// An item's segment of the overview's outer ring while a clean eats it:
/// where it sits and how far the clean has got. `BiteShape` lays it out in
/// points.
struct RingBite: Identifiable {
    let item: Item
    /// Where the segment starts and ends, as shares of the ring clockwise from the top.
    let start: Double
    let end: Double
    /// How far the clean has got, up to 1, and 2 once it has taken the item.
    let eaten: Double

    var id: Item {
        self.item
    }

    /// The same segment, eaten as far as `eaten`.
    func eating(_ eaten: Double) -> RingBite {
        RingBite(item: self.item, start: self.start, end: self.end, eaten: eaten)
    }

    /// How much of the segment still shows: less as the clean goes, none
    /// once it has taken the item.
    var opacity: Double {
        min(1, max(0, 1 - self.eaten / 2))
    }
}
