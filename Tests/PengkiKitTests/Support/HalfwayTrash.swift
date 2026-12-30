import System
@testable import PengkiKit

/// A Trash that takes and gives back all but what `refuses` names, by what
/// its path ends with.
struct HalfwayTrash: TrashService {
    let trash: FolderTrash
    var refuses: String?
    var keeps: String?

    func trash(_ path: String) throws -> String {
        if let refuses, path.hasSuffix(refuses) {
            throw Errno.resourceBusy
        }
        return try self.trash.trash(path)
    }

    func putBack(_ trashed: String, to original: String) throws {
        if let keeps, original.hasSuffix(keeps) {
            throw Errno.resourceBusy
        }
        try self.trash.putBack(trashed, to: original)
    }
}
