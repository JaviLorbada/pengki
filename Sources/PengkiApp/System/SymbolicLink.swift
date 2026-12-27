import Darwin
import Foundation

/// A symbolic link in the home folder, or the place for one.
struct SymbolicLink {
    let path: String

    /// Where the link points, as it's written; nil when there is none.
    var destination: String? {
        try? FileManager.default.destinationOfSymbolicLink(atPath: self.path)
    }

    /// Takes the link away. `unlink` refuses a folder, so one that got the
    /// link's place meanwhile stays; `removeItem` would delete all it holds.
    func remove() throws {
        guard unsafe unlink(self.path) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }
}
