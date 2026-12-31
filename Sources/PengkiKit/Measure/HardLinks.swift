import Darwin

/// The files with more than one hard link met so far, so each counts
/// its blocks once.
struct HardLinks {
    private var seen = Set<FileID>()

    /// A file's blocks, or none when another of its hard links counted them.
    mutating func blocks(of status: stat) -> Int64 {
        if status.st_nlink > 1, !self.seen.insert(FileID(status)).inserted {
            return 0
        }
        return Int64(status.st_blocks)
    }
}
