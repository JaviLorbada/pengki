extension Engine {
    /// Moves to the Trash one of the folders in a custom DerivedData location
    /// that Xcode didn't make, picked by itself. No other clean takes one.
    /// There is no way to delete it for good, since building won't bring it
    /// back. Right before it goes it is checked again: one that `result`
    /// doesn't list, that isn't directly inside the scanned location any
    /// more, that is or holds what Pengki never cleans, that became a git
    /// repository since the scan, or that another folder replaced during these
    /// checks stays, with a warning. `putBack` returns it, and
    /// `ItemResult.restoring` its place in the list.
    public func clean(_ folder: UnrecognizedFolder, of result: ItemResult) async -> CleanOutcome {
        var outcome = CleanOutcome(item: result.item, mode: .trash)
        let location = policy.safePath(policy.expandTilde(result.location))
        guard result.unrecognized?.contains(folder) == true,
              let location, FileSystem.dirname(folder.path).bytesEqual(location)
        else {
            outcome.record(.skipped, of: folder.path, policy: policy, saysWhy: true)
            return outcome
        }

        let checked = FileID(folder.path)
        let protected = ProtectedFolders(policy: policy, environment: config.environment, git: tools.git)
        if let reason = await protected.reason(for: folder.path, levels: nil) {
            let warning = reason.warning(folder.path, policy: policy)
            outcome.record(.kept(warning: warning), of: folder.path, policy: policy, saysWhy: true)
            return outcome
        }

        // Reading all of it takes a while, so these two are asked last.
        guard folder.isRepository || !self.isRepository(folder.path) else {
            let warning = "Skipped \(policy.tilde(folder.path)): it became a git repository since the scan."
            outcome.record(.kept(warning: warning), of: folder.path, policy: policy, saysWhy: true)
            return outcome
        }

        // One gone by now is nothing to keep.
        if let now = FileID(folder.path), now != checked {
            let warning = "Skipped \(policy.tilde(folder.path)): it changed while Pengki checked it."
            outcome.record(.kept(warning: warning), of: folder.path, policy: policy, saysWhy: true)
            return outcome
        }

        var alone = result
        alone.paths = [folder.path]
        // A second try would come after these checks, without them.
        return await self.clean(alone, rest: [], triesAgain: false, mode: .trash, progress: nil)
    }

    /// Whether git keeps a repository in `folder`: in a `.git`, one that links
    /// to a disk that's missing too, or in the folder itself, as a bare one.
    private func isRepository(_ folder: String) -> Bool {
        let files = dependencies.files
        let git = "\(folder)/.git"
        return files.exists(git) || files.isSymlink(git)
            || ["HEAD", "objects", "refs"].allSatisfy { files.exists("\(folder)/\($0)") }
    }
}
