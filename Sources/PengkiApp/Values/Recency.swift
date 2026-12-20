/// How recently something was last used or changed, as its words show it at
/// a glance, in the colors the rest of the app uses: in use now, on a badge
/// as a booted simulator's; used recently, in plain words with nothing to
/// flag; or unused, on a badge flagged as runtimes and simulators are.
enum Recency {
    /// In use now.
    case inUse
    /// Used or changed more recently than Settings' "Flag as unused after".
    case recent
    /// Untouched at least as long as Settings' "Flag as unused after".
    case unused
}
