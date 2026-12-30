import System

/// Removing an emulator, or a folder of Gradle's. A scan never does, nor does
/// any clean; only an explicit request for one.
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

    /// Moves one folder directly in `~/.gradle` to the Trash, or an emulator
    /// with the files that start it, and no other kind of entry. There is no
    /// way to delete one for good. Right before it goes it is checked again:
    /// one that now leads elsewhere, or has another disk mounted in it, stays.
    public func moveToTrash(_ entry: AndroidEntry) async -> AndroidRemoval {
        let shown = self.policy.tilde(entry.path)
        guard let approved = FileID(entry.path) else {
            return FileSystem.lookupFailure(entry.path)
                .map { .stayed(warning: "Couldn't move \(shown) to the Trash: \($0.explanation).") } ?? .gone
        }
        guard self.isInItsPlace(entry), self.policy.stillSafe(entry.path) else {
            return .stayed(warning: "Skipped \(shown): it changed since the scan. Scan again to see what is there.")
        }

        // Last, as close as it gets to the folder going.
        if let warning = self.disks.reasonToKeep(entry.path, policy: self.policy) {
            return .stayed(warning: warning)
        }

        // The large folder last: whatever stops a file, it hasn't moved.
        let startFiles = entry.kind == .emulator ? self.startFiles(of: entry.path, id: approved) : []
        let files = startFiles.compactMap { file in file.id.map { (path: file.path, approved: $0) } }
        return self.trashTogether(files + [(entry.path, approved)])
    }

    /// Puts back what `moveToTrash` moved, by the rules a clean's Put Back has.
    public func putBack(_ removed: [CleanOutcome.Removed]) async -> PutBackOutcome {
        removed.reduce(PutBackOutcome()) { $0.adding(self.putBack($1)) }
    }

    /// Whether it is directly in the folder its kind is listed from.
    private func isInItsPlace(_ entry: AndroidEntry) -> Bool {
        let folder: String? = switch entry.kind {
        case .gradleCache:
            ".gradle"
        case .emulator where entry.path.hasSuffix(".avd"):
            ".android/avd"
        default:
            nil
        }
        return folder
            .flatMap { FileSystem.physicalDirectory("\(self.policy.homeReal)/\($0)") }?
            .bytesEqual(FileSystem.dirname(entry.path)) ?? false
    }

    /// The files beside an emulator that start it, whatever their name, and
    /// the one with its name when that can't be told: the link itself, or the
    /// file as it is. One that leads to another folder starts another
    /// emulator, so it isn't among them.
    private func startFiles(of emulator: String, id: FileID) -> [EmulatorStartFile] {
        let folder = FileSystem.dirname(emulator)
        let own = "\(emulator.removingSuffix(".avd")).ini"
        let listed = self.dependencies
            .files
            .globNames(folder)
            .filter { $0.hasSuffix(".ini") }
            .map { "\(folder)/\($0)" }
        // A folder that can't be listed still opens the file with its name.
        return (listed.contains(own) ? listed : listed + [own])
            .map { EmulatorStartFile($0, android: "\(self.policy.homeReal)/.android") }
            .filter { $0.id != nil && ($0.starts(id) || (!$0.isClear && $0.path == own)) }
    }

    /// Moves every part to the Trash, or none: when one stays, those before it
    /// come back.
    private func trashTogether(_ parts: [(path: String, approved: FileID)]) -> AndroidRemoval {
        var removed: [CleanOutcome.Removed] = []
        for part in parts {
            var warning = "Couldn't move \(self.policy.tilde(part.path)) to the Trash"
            do {
                switch try self.trash(part.path, approved: part.approved) {
                case let .removed(one):
                    removed.append(one)
                    continue
                case let .kept(reason):
                    warning = reason
                case .gone,
                     .skipped,
                     .failed:
                    warning += "."
                }
            } catch {
                warning += Errno(error).map { ": \($0.explanation)." } ?? "."
            }
            let left = removed.filter { self.putBack($0).restored.isEmpty }.map { one in
                " \(self.policy.tilde(one.original)) couldn't be put back. It is in the Trash, "
                    + "\(self.policy.tilde(one.trashed ?? "")), and the emulator needs it to start."
            }
            return .stayed(warning: warning + left.joined())
        }
        return .moved(removed)
    }
}
