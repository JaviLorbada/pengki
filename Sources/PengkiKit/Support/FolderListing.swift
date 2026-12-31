/// What a folder holds, as far as it could be listed.
public struct FolderListing: Sendable {
    /// The names in it, without `.` and `..`, in no particular order. None for
    /// a folder that isn't there.
    public let names: [String]
    /// Whether they are all of them: not when the folder couldn't be opened,
    /// or read to its end.
    public let isWhole: Bool
}
