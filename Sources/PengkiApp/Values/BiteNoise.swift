import PengkiKit

/// The small differences between one bite and the next, and between its
/// crumbs: numbers that look random but come out the same for the same
/// item's same bite every time, so a bite doesn't change as it is drawn.
struct BiteNoise {
    private let seed: UInt64

    init(item: Item, bite: Int) {
        // FNV-1a over the item's name, then the bite mixed in.
        let name = item.rawValue
            .utf8
            .reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
        self.init(seed: name ^ (UInt64(bite) &* 0x9E37_79B9_7F4A_7C15))
    }

    init(seed: UInt64) {
        self.seed = seed
    }

    /// A number from 0 up to 1, the same for the same `index`.
    func value(_ index: Int) -> Double {
        // SplitMix64.
        var mixed = self.seed &+ (UInt64(index + 1) &* 0x9E37_79B9_7F4A_7C15)
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        mixed ^= mixed >> 31
        return Double(mixed >> 11) / Double(UInt64(1) << 53)
    }
}
