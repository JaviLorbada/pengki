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

    /// Whether an emulator is running, and what the file with its name does
    /// when that isn't just starting it. None of it holds the emulator back.
    public func emulatorUse(_ emulator: AndroidEntry) async -> EmulatorUse {
        guard let id = FileID(emulator.path) else {
            return EmulatorUse(isRunning: nil)
        }

        // One that can't be listed may hold a file by another name.
        let folder = FileSystem.dirname(emulator.path)
        let isClosed = FileSystem.isUnreadable(folder)
        let files = self.startFiles(of: emulator.path, id: id)
        var answers: [Bool?] = isClosed ? [nil] : []
        for file in files {
            await answers.append(self.tools.emulators.isRunning(file.name))
        }
        let isRunning: Bool? = if answers.contains(true) {
            true
        } else {
            answers.contains(nil) ? nil : false
        }

        let own = self.startFile(self.ownStartFile(of: emulator.path))
        return EmulatorUse(
            isRunning: isRunning,
            otherStart: own.isClear && !own.starts(id)
                ? OtherEmulatorStart(
                    file: FileSystem.basename(own.path),
                    folder: own.place(otherThan: id).map(self.policy.tilde),
                    isThere: own.leadsSomewhere,
                )
                : nil,
            unclearFile: files.first(where: { !$0.isClear }).map { FileSystem.basename($0.path) },
            closedFolder: isClosed ? self.policy.tilde(folder) : nil,
        )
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

    /// Puts back what `moveToTrash` moved, by the rules a clean's Put Back
    /// has: all of it, or none. `parts` keeps what is in the Trash after it,
    /// and where, and nothing once the folder itself left the Trash.
    public func putBack(_ parts: inout [CleanOutcome.Removed]) async -> PutBackOutcome {
        let missing = parts.filter { $0.trashed.map(self.leftTheTrash) ?? false }.map(\.original)
        guard missing.isEmpty else {
            if let folder = parts.last?.original, missing.contains(folder) {
                parts = []
            }
            return PutBackOutcome(failed: missing, missing: missing)
        }

        for (index, part) in parts.enumerated() {
            let outcome = self.putBack(part)
            guard outcome.restored.isEmpty else {
                continue
            }

            // Those before it return to the Trash, where they can have another name now.
            let back = parts[..<index]
            let again = back.compactMap(self.trashAgain)
            let stayed = back.map(\.original).filter { path in !again.contains { $0.original == path } }
            parts = again + parts[index...]
            return PutBackOutcome(restored: stayed).adding(outcome)
        }

        let restored = parts.map(\.original)
        parts = []
        return PutBackOutcome(restored: restored)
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
        let own = self.ownStartFile(of: emulator)
        let listed = self.dependencies
            .files
            .globNames(folder)
            .filter { $0.hasSuffix(".ini") }
            .map { "\(folder)/\($0)" }
        // A folder that can't be listed still opens the file with its name.
        return (listed.contains(own) ? listed : listed + [own])
            .map(self.startFile)
            .filter { $0.id != nil && ($0.starts(id) || (!$0.isClear && $0.path == own)) }
    }

    private func startFile(_ path: String) -> EmulatorStartFile {
        EmulatorStartFile(path, android: "\(self.policy.homeReal)/.android")
    }

    /// `Pixel_8.ini` for `Pixel_8.avd`, whether it is there or not.
    private func ownStartFile(of emulator: String) -> String {
        "\(emulator.removingSuffix(".avd")).ini"
    }

    /// Moves every part to the Trash, or none: when one stays, those before it
    /// come back.
    private func trashTogether(_ parts: [(path: String, approved: FileID)]) -> AndroidRemoval {
        var removed: [CleanOutcome.Removed] = []
        for part in parts {
            var warning = "Couldn't move \(self.policy.tilde(part.path)) to the Trash"
            do {
                switch try self.isStill(part.path, part.approved)
                    ? self.trash(part.path, approved: part.approved)
                    : .kept(warning: "Skipped \(self.policy.tilde(part.path)): it changed since Pengki checked it.")
                {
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
            let left = removed.filter { self.putBack($0).restored.isEmpty }
            let places = left.map { one in
                " \(self.policy.tilde(one.original)) couldn't be put back. It is in the Trash, "
                    + "\(self.policy.tilde(one.trashed ?? "")), and the emulator needs it to start."
            }
            return .stayed(warning: warning + places.joined(), left: left)
        }
        return .moved(removed)
    }

    /// Whether `path` still holds what was there, in a folder that leads nowhere
    /// else. A move to the Trash goes by the path, so it is asked right before.
    private func isStill(_ path: String, _ known: FileID) -> Bool {
        guard self.isIntact(FileSystem.dirname(path)), let there = FileID(path) else {
            return false
        }

        return !known.isAnother(than: there, keepsIDs: FileSystem.keepsFileIDs(path))
    }

    /// Moves what was just put back to the Trash once more, or nil when it stays.
    private func trashAgain(_ part: CleanOutcome.Removed) -> CleanOutcome.Removed? {
        guard let id = part.trashedID, self.isStill(part.original, id),
              case let .removed(again)? = try? self.trash(part.original, approved: id)
        else {
            return nil
        }

        return again
    }
}
