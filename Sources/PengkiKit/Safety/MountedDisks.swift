import System

/// Finds a disk mounted in a folder. Deleting the folder would empty that
/// disk too, and the Trash would take it along, so the folder is kept whole.
struct MountedDisks {
    let reader: any MountPointsReading

    /// Where the disks mounted in `folder`, resolved, sit in it. A folder that
    /// is itself one doesn't count: what it holds is what the scan listed.
    /// Letter case is ignored, as most disks do.
    func disks(in folder: String) throws(Errno) -> [String] {
        let folder = self.seenFromRoot(folder)
        let start = "\(folder.lowercased())/"
        let depth = folder.split(separator: "/").count
        return try self.reader
            .mountPoints()
            .map(self.seenFromRoot)
            .filter { $0.lowercased().hasPrefix(start) }
            .sortedBytewise()
            .map { $0.split(separator: "/").dropFirst(depth).joined(separator: "/") }
    }

    /// The path without the data volume's own folder, where macOS mounts it:
    /// `/Users/me` for `/System/Volumes/Data/Users/me`, which is the same one.
    private func seenFromRoot(_ path: String) -> String {
        path.hasPrefix("/System/Volumes/Data/") ? path.removingPrefix("/System/Volumes/Data") : path
    }

    /// The warning that says why `folder` stays, and what to do about a disk
    /// in it, or nil when it can go.
    func reasonToKeep(_ folder: String, policy: PathPolicy) -> String? {
        do throws(Errno) {
            return try self.disks(in: folder).first.map {
                "Skipped \(policy.tilde(folder)): another disk is mounted in it, \($0). "
                    + "Eject the disk to clean this folder."
            }
        } catch {
            return "Skipped \(policy.tilde(folder)): Pengki couldn't tell whether another disk is mounted in it."
        }
    }
}
