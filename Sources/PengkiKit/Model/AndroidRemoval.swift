/// What moving an emulator or one of Gradle's folders to the Trash did.
public enum AndroidRemoval: Sendable, Equatable {
    /// It is in the Trash, to put back: a folder, or an emulator's with the
    /// files that start it.
    case moved([CleanOutcome.Removed])
    /// Something else removed it since the scan.
    case gone
    /// It stayed, and why.
    case stayed(warning: String)
}
