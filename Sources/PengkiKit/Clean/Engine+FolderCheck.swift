extension Engine {
    /// Looks through a folder Xcode didn't make for git repositories, at any
    /// depth, off the main actor, and notes which folder it is. The scan
    /// looks only at its top, since looking deeper walks the whole folder.
    /// The clones SwiftPM and Xcode make as they resolve packages don't
    /// count. Cancelling the task stops the walk.
    public func check(_ folder: UnrecognizedFolder) async -> FolderCheck {
        await self.check(folder, walker: FileTree())
    }

    func check(_ folder: UnrecognizedFolder, walker: any FolderWalking) async -> FolderCheck {
        let id = FileID(folder.path)
        let repository = await RepositorySearch().find(in: folder.path, walker: walker)
        // What was found may be another folder's, when one took its place meanwhile.
        guard let id, FileID(folder.path) == id else {
            // One it can't look at isn't taken for gone.
            let isGone = !FileSystem.existsOrIsSymlink(folder.path) && FileSystem.lookupFailure(folder.path) == nil
            return FolderCheck(repository: .unknown, id: nil, isGone: isGone)
        }

        return FolderCheck(repository: repository, id: id)
    }
}
