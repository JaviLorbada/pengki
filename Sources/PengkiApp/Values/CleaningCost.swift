/// What someone waits for after cleaning an item, in their usual work. An
/// item that mixes two takes the one that takes most of the wait; what else
/// happens is in `Item.whatHappens`.
enum CleaningCost: CaseIterable {
    /// Nothing they still use has to be made again.
    case nothing
    /// A tool makes it again on this Mac, as it builds, installs or
    /// connects a device.
    case rebuild
    /// It comes from the internet again, on its own or with an install.
    case download
}
