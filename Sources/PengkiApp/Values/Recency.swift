/// How recently something was last used or changed, in the steps its label's
/// color shows, so what is no longer used stands out at a glance.
enum Recency {
    /// In use now.
    case inUse
    /// Within the last week.
    case thisWeek
    /// Longer ago, but not as long as Settings' "Flag as unused after".
    case lately
    /// Untouched at least as long as Settings' "Flag as unused after".
    case unused
}
