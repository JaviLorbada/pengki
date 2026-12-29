/// How recently something was last used or changed, as its words show it at
/// a glance, in the colors the rest of the app uses: in use now, on a badge
/// as a booted simulator's; just changed, on a badge that says to be careful;
/// used recently, in plain words with nothing to flag; or unused, on a badge
/// flagged as runtimes and simulators are.
enum Recency {
    /// In use now.
    case inUse
    /// Changed so recently that a build may be running in it, so it doesn't
    /// count yet.
    case justChanged
    /// Used or changed more recently than Settings' "Flag as unused after".
    case recent
    /// Untouched at least as long as Settings' "Flag as unused after".
    case unused
}
