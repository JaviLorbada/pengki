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
        let before = await self.place(folder.path)
        let repository = await RepositorySearch().find(in: folder.path, walker: walker)
        // What was found may be another folder's, when one took its place meanwhile.
        let now = await self.place(folder.path)
        guard let id = before.id, now.id == id else {
            return FolderCheck(repository: .unknown, id: nil, isGone: now.isGone)
        }

        return FolderCheck(repository: repository, id: id)
    }

    /// Which folder is at `path`, or whether nothing is; neither once the
    /// task is cancelled, as on a volume that doesn't answer.
    private func place(_ path: String) async -> (id: FileID?, isGone: Bool) {
        await DetachedRead {
            // One it can't look at isn't taken for gone.
            (FileID(path), !FileSystem.existsOrIsSymlink(path) && FileSystem.lookupFailure(path) == nil)
        }.value() ?? (nil, false)
    }
}
