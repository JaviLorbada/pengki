import PengkiKit

/// An item's block in the overview while a clean eats it, or as much of it
/// as goes when only parts do. `BlockShape` lays its bites out in points.
struct BlockBite: Identifiable, Bitten {
    let item: Item
    /// How much of the block goes, from 0 to 1.
    let portion: Double
    let eaten: Double

    var id: Item {
        self.item
    }

    /// The same block, eaten as far as `eaten`.
    func eating(_ eaten: Double) -> BlockBite {
        BlockBite(item: self.item, portion: self.portion, eaten: eaten)
    }
}
