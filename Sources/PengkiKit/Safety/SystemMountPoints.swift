import Darwin
public import System

/// The mount points macOS lists, as it last knew them: it asks no disk, so a
/// network share that doesn't answer can't hold it up.
public struct SystemMountPoints: MountPointsReading {
    public init() {}

    public func mountPoints() throws(Errno) -> [String] {
        var room = 64
        while true {
            var disks = Array(repeating: statfs(), count: room)
            let size = Int32(room * MemoryLayout<statfs>.stride)
            let count = unsafe Int(getfsstat(&disks, size, MNT_NOWAIT))
            guard count >= 0 else {
                throw Errno(rawValue: errno)
            }

            // A full list may have been cut short.
            if count < room {
                return disks.prefix(count).map(self.path)
            }
            room *= 2
        }
    }

    /// Where `disk` is mounted, as its path is seen from `/`.
    private func path(of disk: statfs) -> String {
        let path = withUnsafeBytes(of: disk.f_mntonname) { bytes in
            unsafe String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
        return path.hasPrefix("/System/Volumes/Data/") ? path.removingPrefix("/System/Volumes/Data") : path
    }
}
