extension Engine {
    /// Moves to the Trash one of the folders in a custom DerivedData location
    /// that Xcode didn't make, picked by itself. No other clean takes one.
    /// There is no way to delete it for good, since building won't bring it
    /// back. Right before it goes it is checked again: one that `result`
    /// doesn't list, that isn't directly inside the scanned location any
    /// more, that is or holds what Pengki never cleans, where a git
    /// repository the question didn't name turned up, or that another folder
    /// replaced since the question's check stays, with a warning. `putBack`
    /// returns it, and `ItemResult.restoring` its place in the list.
    /// - Parameter told: what `check(_:)` found, as the question said it.
    ///   The repositories told of can go; a folder it couldn't look all
    ///   through stays.
    public func clean(
        _ folder: UnrecognizedFolder,
        of result: ItemResult,
        told: FolderCheck,
    ) async -> CleanOutcome {
        var outcome = CleanOutcome(item: result.item, mode: .trash)
        let location = policy.safePath(policy.expandTilde(result.location))
        guard result.unrecognized?.contains(folder) == true,
              let location, FileSystem.dirname(folder.path).bytesEqual(location)
        else {
            outcome.record(.skipped, of: folder.path, policy: policy, saysWhy: true)
            return outcome
        }

        let checked = FileID(folder.path)
        // The question told of the folder that was there, not of this one.
        if told.repository != .unknown, let checked, checked != told.id {
            let warning = "Skipped \(policy.tilde(folder.path)): another folder took its place since Pengki asked."
            outcome.record(.kept(warning: warning), of: folder.path, policy: policy, saysWhy: true)
            return outcome
        }

        let protected = ProtectedFolders(policy: policy, environment: config.environment, git: tools.git)
        if let reason = await protected.reason(for: folder.path, levels: nil) {
            let warning = reason.warning(folder.path, policy: policy)
            outcome.record(.kept(warning: warning), of: folder.path, policy: policy, saysWhy: true)
            return outcome
        }
        // One already gone can't be searched, and is nothing to keep.
        if dependencies.files.exists(folder.path),
           let news = await self.check(folder).repository.news(since: told.repository)
        {
            let warning = "Skipped \(policy.tilde(folder.path)): \(news)"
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
        // No scan measures it, and the item's size isn't its.
        alone.folderKilobytes = [:]
        // A second try would come after these checks, without them.
        let asked = OtherFolders(folder, told: told)
        return await self.clean(alone, others: asked, triesAgain: false, mode: .trash, progress: nil)
    }
}

extension RepositoryFinding {
    /// Why a folder where this is found now stays, after the question said
    /// `told`; nil when it told of every one, and could look all through it.
    fileprivate func news(since told: RepositoryFinding) -> String? {
        guard let now = self.repositories, let named = told.repositories else {
            return "Pengki couldn't look all through it for git repositories."
        }
        guard !now.itself || named.itself else {
            return "it became a git repository since Pengki asked."
        }

        let new = now.inside.filter { path in !named.inside.contains { $0.bytesEqual(path) } }
        return new.isEmpty
            ? nil
            : "a git repository turned up in it since Pengki asked, \(new.joined(separator: ", "))."
    }

    /// Those it tells of; nil when it can't tell of all.
    private var repositories: (itself: Bool, inside: [String])? {
        switch self {
        case .notFound:
            (false, [])
        case let .found(itself, inside):
            (itself, inside)
        case .unknown:
            nil
        }
    }
}
