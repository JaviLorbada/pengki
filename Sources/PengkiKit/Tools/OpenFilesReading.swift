/// Which programs are at work in a folder, by the files they have open.
public protocol OpenFilesReading: Sendable {
    /// The name of a program with a file open in each of `folders`, by folder.
    /// One left out may still have a build in it, which opens files only some
    /// of the time.
    func programs(in folders: [String]) async -> [String: String]
}
