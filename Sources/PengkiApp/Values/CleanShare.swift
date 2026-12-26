/// How much of an item the clean that runs, or ran last, takes: all of it,
/// or the parts that were ticked. The ring eats that share of its segment.
struct CleanShare {
    /// The item's size as the clean started, which its segment keeps until
    /// the clean ends.
    let before: Int64
    /// What the clean set out to take, and once it is over, what it took.
    let taking: Int64
    /// The least of the ring one bite takes: about as far along it as it is thick.
    private let leastBite = 0.035

    var isWhole: Bool {
        self.taking >= self.before
    }

    /// How much of the item it takes, from 0 to 1.
    var fraction: Double {
        self.isWhole ? 1 : Double(self.taking) / Double(self.before)
    }

    /// What it takes of a segment that is `segment` of the ring: enough for
    /// a bite to show, however small the folder, and never all of it while
    /// something stays.
    func portion(of segment: Double) -> Double {
        guard !self.isWhole else {
            return segment
        }

        let exact = segment * self.fraction
        return max(exact, min(self.leastBite, segment * 0.6))
    }
}
