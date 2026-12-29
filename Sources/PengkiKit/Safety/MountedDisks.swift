import System

/// Finds a disk mounted in a folder. Deleting the folder would empty that
/// disk too, and the Trash would take it along, so the folder is kept whole.
struct MountedDisks {
    let reader: any MountPointsReading

    /// Where the first disk mounted in `folder`, resolved, sits in it; nil
    /// when none is. A folder that is itself one doesn't count: what it holds
    /// is what the scan listed. Letter case is ignored, as most disks do.
    func disk(in folder: String) throws(Errno) -> String? {
        let start = "\(folder.lowercased())/"
        let depth = folder.split(separator: "/").count
        return try self.reader
            .mountPoints()
            .filter { $0.lowercased().hasPrefix(start) }
            .sortedBytewise()
            .first
            .map { $0.split(separator: "/").dropFirst(depth).joined(separator: "/") }
    }

    /// The warning that says why `folder` stays, or nil when it can go.
    func reasonToKeep(_ folder: String, policy: PathPolicy) -> String? {
        do throws(Errno) {
            return try self.disk(in: folder).map {
                "Skipped \(policy.tilde(folder)): another disk is mounted in it, \($0)."
            }
        } catch {
            return "Skipped \(policy.tilde(folder)): Pengki couldn't tell whether another disk is mounted in it."
        }
    }
}
