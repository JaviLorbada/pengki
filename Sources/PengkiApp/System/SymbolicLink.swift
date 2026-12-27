import Darwin
import Foundation

/// A symbolic link in the home folder, or the place for one.
struct SymbolicLink {
    let path: String

    /// Where the link points, as it's written; nil when there is none.
    var destination: String? {
        try? FileManager.default.destinationOfSymbolicLink(atPath: self.path)
    }

    /// Whether macOS won't say what is at the path, as in a folder without
    /// permission. That is never the same as nothing there.
    var isUnreadable: Bool {
        var info = stat()
        return unsafe lstat(self.path, &info) != 0 && ![ENOENT, ENOTDIR].contains(errno)
    }

    /// Whether the link leads nowhere, for sure: not when macOS won't let the
    /// app look there. The system follows it, so a relative one is read from
    /// its own folder, not from the app's current one.
    var isBroken: Bool {
        guard self.destination != nil else {
            return false
        }

        var info = stat()
        return unsafe stat(self.path, &info) != 0 && [ENOENT, ENOTDIR, ELOOP].contains(errno)
    }

    /// Takes the link away if it leads to `destination`. It moves aside first,
    /// so what is looked at is what goes: a file, a folder or another link that
    /// got its place meanwhile goes back, replacing nothing.
    func remove(leadingTo destination: String) throws {
        let aside = SymbolicLink(path: "\(self.path).\(UUID().uuidString)")
        try self.check(unsafe rename(self.path, aside.path))
        guard aside.destination == destination else {
            try self.putBack(aside.path)
            return
        }
        guard unsafe unlink(aside.path) == 0 else {
            // Kept, since putting the link back can change it.
            let code = errno
            try self.putBack(aside.path)
            throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
        }
    }

    /// Gives what was set aside at `path` the link's name again, replacing
    /// nothing. When it can't, it stays there, and the error says so.
    func putBack(_ path: String) throws(SetAsideError) {
        guard unsafe renamex_np(path, self.path, UInt32(RENAME_EXCL)) == 0 else {
            throw SetAsideError(path: path)
        }
    }

    /// Throws the system's reason when a call to it failed.
    private func check(_ result: Int32) throws {
        guard result == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }
}
