/// What moving one big thing to the Trash did.
public enum LargeThingRemoval: Sendable, Equatable {
    /// It is in the Trash, to put back.
    case moved(CleanOutcome.Removed)
    /// It stayed: right before, there was something the question didn't say.
    /// What Pengki found then, to ask again with.
    case changed(LargeThingCheck, warning: String)
    /// It stayed, and why.
    case stayed(warning: String)
}
