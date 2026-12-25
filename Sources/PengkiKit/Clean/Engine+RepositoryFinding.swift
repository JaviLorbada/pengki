extension Engine {
    /// Looks through a folder Xcode didn't make for a git repository, at any
    /// depth, off the main actor. The scan looks only at its top, since
    /// looking deeper walks the whole folder. The clones SwiftPM and Xcode
    /// make as they resolve packages don't count. Cancelling the task stops
    /// the walk.
    public func repository(in folder: UnrecognizedFolder) async -> RepositoryFinding {
        await RepositorySearch(skipsPackageClones: true).find(in: folder.path)
    }
}
