import System

/// Removing what Gradle keeps. A scan never does, nor does any clean; only an
/// explicit request for one folder.
extension Engine {
    /// What uses Gradle's folders right now. It holds nothing back: the
    /// question says it, and the person decides.
    public func gradleUse() async -> GradleUse {
        var running = Set<GradleUser>()
        var unknown = Set<GradleUser>()
        for user in GradleUser.allCases {
            switch await self.tools.gradleUsers.isRunning(user) {
            case true?:
                running.insert(user)
            case false?:
                break
            case nil:
                unknown.insert(user)
            }
        }
        return GradleUse(running: running, unknown: unknown)
    }

    /// Moves one folder directly in `~/.gradle` to the Trash, and no other
    /// kind of entry. There is no way to delete one for good. Right before it
    /// goes it is checked again: one that now leads elsewhere, or has another
    /// disk mounted in it, stays.
    public func moveToTrash(_ entry: AndroidEntry) async -> AndroidRemoval {
        let shown = self.policy.tilde(entry.path)
        guard let approved = FileID(entry.path) else {
            return FileSystem.lookupFailure(entry.path)
                .map { .stayed(warning: "Couldn't move \(shown) to the Trash: \($0.explanation).") } ?? .gone
        }

        let gradle = FileSystem.physicalDirectory("\(self.policy.homeReal)/.gradle")
        guard entry.kind == .gradleCache, self.policy.stillSafe(entry.path),
              gradle?.bytesEqual(FileSystem.dirname(entry.path)) == true
        else {
            return .stayed(warning: "Skipped \(shown): it changed since the scan. Scan again to see what is there.")
        }

        // Last, as close as it gets to the folder going.
        if let warning = self.disks.reasonToKeep(entry.path, policy: self.policy) {
            return .stayed(warning: warning)
        }

        do {
            switch try self.trash(entry.path, approved: approved) {
            case let .removed(removed):
                return .moved(removed)
            case let .kept(warning):
                return .stayed(warning: warning)
            case .gone,
                 .skipped,
                 .failed:
                return .stayed(warning: "Couldn't move \(shown) to the Trash.")
            }
        } catch {
            let reason = Errno(error).map { ": \($0.explanation)" } ?? ""
            return .stayed(warning: "Couldn't move \(shown) to the Trash\(reason).")
        }
    }

    /// Puts back what `moveToTrash` moved, by the rules a clean's Put Back has.
    public func putBack(_ removed: [CleanOutcome.Removed]) async -> PutBackOutcome {
        removed.reduce(PutBackOutcome()) { $0.adding(self.putBack($1)) }
    }
}
