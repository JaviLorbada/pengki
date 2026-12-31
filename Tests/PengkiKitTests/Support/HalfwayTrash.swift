import System
@testable import PengkiKit

/// A Trash that takes and gives back all but what `refuses` names, by what
/// its path ends with.
struct HalfwayTrash: TrashService {
    let trash: FolderTrash
    var refuses: String?
    var keeps: String?
    /// Called after each move, there or back, and each refusal, with the path
    /// outside the Trash.
    var afterEach: @Sendable (String) -> Void = { _ in }

    func trash(_ path: String) throws -> String {
        defer { self.afterEach(path) }
        if let refuses, path.hasSuffix(refuses) {
            throw Errno.resourceBusy
        }
        return try self.trash.trash(path)
    }

    func putBack(_ trashed: String, to original: String) throws {
        defer { self.afterEach(original) }
        if let keeps, original.hasSuffix(keeps) {
            throw Errno.resourceBusy
        }
        try self.trash.putBack(trashed, to: original)
    }
}
