/// What moving one of Android's or Gradle's folders to the Trash did.
public enum AndroidRemoval: Sendable, Equatable {
    /// It is in the Trash, to put back.
    case moved(CleanOutcome.Removed)
    /// Something else removed it since the scan.
    case gone
    /// It stayed, and why.
    case stayed(warning: String)
}
