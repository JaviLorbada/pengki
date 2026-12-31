/// What a ring's bites are drawn from: the segments the clean that runs, or
/// ran last, eats.
struct RingMeal {
    let bites: [RingBite]
    let isCleaning: Bool
    /// That clean, by number: the bites of each are its own.
    let cleanNumber: Int
}
