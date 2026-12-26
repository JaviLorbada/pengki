extension Engine {
    /// Moves to the Trash one of the folders in a custom DerivedData location
    /// that Xcode didn't make, picked by itself. No other clean takes one.
    /// There is no way to delete it for good, since building won't bring it
    /// back. Right before it goes it is checked again: one that `result`
    /// doesn't list, that isn't directly inside the scanned location any
    /// more, that is or holds what Pengki never cleans, where a git
    /// repository turned up since the question, or that another folder
    /// replaced during these checks stays, with a warning. `putBack` returns
    /// it, and `ItemResult.restoring` its place in the list.
    /// - Parameter told: what `repository(in:)` found, as the question said
    ///   it. One told of can go; a folder it couldn't look all through stays.
    public func clean(
        _ folder: UnrecognizedFolder,
        of result: ItemResult,
        told: RepositoryFinding,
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
        let protected = ProtectedFolders(policy: policy, environment: config.environment, git: tools.git)
        if let reason = await protected.reason(for: folder.path, levels: nil) {
            let warning = reason.warning(folder.path, policy: policy)
            outcome.record(.kept(warning: warning), of: folder.path, policy: policy, saysWhy: true)
            return outcome
        }
        // One already gone can't be searched, and is nothing to keep.
        if dependencies.files.exists(folder.path), let news = await self.news(of: folder, since: told) {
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
        // A second try would come after these checks, without them.
        return await self.clean(alone, others: OtherFolders(), triesAgain: false, mode: .trash, progress: nil)
    }

    /// Why `folder` stays after the question said `told`; nil when it can go.
    private func news(of folder: UnrecognizedFolder, since told: RepositoryFinding) async -> String? {
        switch told {
        case .notFound:
            await self.repository(in: folder).news
        case .isRepository,
             .holds:
            nil
        case .unknown:
            told.news
        }
    }
}

extension RepositoryFinding {
    /// Why a folder stays when the question said there was none in it; nil
    /// when there still is none.
    fileprivate var news: String? {
        switch self {
        case .notFound:
            nil
        case .isRepository:
            "it became a git repository since Pengki asked."
        case let .holds(repository):
            "a git repository turned up in it since Pengki asked, \(repository)."
        case .unknown:
            "Pengki couldn't look all through it for git repositories."
        }
    }
}
