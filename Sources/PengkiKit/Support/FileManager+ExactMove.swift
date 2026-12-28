import Foundation
import System

extension FileManager {
    /// Moves an item to exactly `destination`, by a rename that refuses a
    /// symlink anywhere in either path and never replaces anything.
    /// `moveItem` would follow a link that took a folder's place since the
    /// paths were checked. It still does the move where such a rename can't
    /// work: to another volume, and on one like exFAT that doesn't know how.
    func moveExactly(from source: String, to destination: String) throws {
        guard unsafe renamex_np(source, destination, UInt32(RENAME_EXCL | RENAME_NOFOLLOW_ANY)) != 0 else {
            return
        }

        let reason = Errno(rawValue: errno)
        guard reason == .improperLink || reason == .notSupported else {
            throw reason
        }

        try self.moveItem(atPath: source, toPath: destination)
    }
}
