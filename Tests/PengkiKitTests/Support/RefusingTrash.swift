import System
@testable import PengkiKit

/// A Trash that refuses every folder, and runs `onTry` each time.
struct RefusingTrash: TrashService {
    let onTry: @Sendable (String) -> Void

    func trash(_ path: String) throws -> String {
        self.onTry(path)
        throw Errno.resourceBusy
    }

    func putBack(_: String, to _: String) throws {
        throw Errno.resourceBusy
    }
}
