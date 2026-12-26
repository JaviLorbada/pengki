/// What a clean eats bite by bite in a chart: a segment of the ring
/// (`RingBite`) or a block.
protocol Bitten {
    /// How far the clean has got, up to 1, and 2 once it has taken the item.
    var eaten: Double { get }
}

extension Bitten {
    /// How much of it shows with Reduce Motion, which fades it instead of
    /// biting it: less as the clean goes, none once it has taken the item.
    var opacity: Double {
        min(1, max(0, 1 - self.eaten / 2))
    }

    /// The bites the clean has got to, of the `count` it takes: the first as
    /// it starts, the last once it has taken the item, not as soon as its
    /// progress is full, since a cache that has grown since the scan is
    /// still being deleted then. When one bite takes it all, that one waits
    /// for then, so it isn't gone before anything is.
    func taken(of count: Int) -> Int {
        guard self.eaten < 2 else {
            return count
        }
        guard count > 1 else {
            return 0
        }

        return min(count - 1, 1 + Int(max(0, self.eaten) * Double(count - 1)))
    }
}
