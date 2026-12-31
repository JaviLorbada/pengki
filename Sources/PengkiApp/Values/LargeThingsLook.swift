/// How far the look for the big things no other screen lists got.
enum LargeThingsLook {
    /// None since the last scan started.
    case due
    case looking
    case ended
}
