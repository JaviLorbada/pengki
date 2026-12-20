/// A bite's edge as it crosses the ring: an arch with three uneven tooth
/// marks, the middle one deepest, as on the app icon's bite. Sizes are in
/// the ring's thickness.
struct BiteProfile {
    /// Each tooth: its middle and half its width across the ring, from the
    /// hole to the rim, and how far past the arch it reaches.
    private let teeth = [
        (middle: 0.18, half: 0.14, reach: 0.12),
        (middle: 0.5, half: 0.18, reach: 0.17),
        (middle: 0.82, half: 0.14, reach: 0.1),
    ]
    /// How far the arch's ends, at the hole and the rim, lag behind its middle.
    private let arch = 0.25

    /// How far ahead of its arch's middle the bite reaches `across` the
    /// ring, 0 at the hole and 1 at the rim, its teeth and arch `teeth` and
    /// `arch` times as deep.
    func reach(across: Double, teeth: Double, arch: Double) -> Double {
        let bend = 2 * across - 1
        return self.teeth.reduce(-self.arch * arch * bend * bend) { reach, tooth in
            let offset = (across - tooth.middle) / tooth.half
            guard abs(offset) < 1 else {
                return reach
            }

            return reach + tooth.reach * teeth * (1 - offset * offset).squareRoot()
        }
    }
}
