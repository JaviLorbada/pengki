/// How recently something was last used or changed, as its label's color
/// says it at a glance, in the colors the rest of the app uses: in use now,
/// as a booted simulator is; used recently, with nothing to flag; or
/// unused, flagged as runtimes and simulators are.
enum Recency {
    /// In use now.
    case inUse
    /// Used or changed more recently than Settings' "Flag as unused after".
    case recent
    /// Untouched at least as long as Settings' "Flag as unused after".
    case unused
}
