import Darwin
import Dispatch
import Synchronization
@testable import PengkiKit

/// The disk as it is, keeping the quality of service of each thread that
/// walks it.
final class PriorityWalk: FolderWalking {
    private let seen = Mutex<[DispatchQoS.QoSClass?]>([])

    /// What each walk's thread ran at, in the order they started.
    var qualities: [DispatchQoS.QoSClass?] {
        self.seen.withLock { $0 }
    }

    func walk(_ root: String, _ visit: (FileTree.Entry) -> FileTree.Decision) {
        self.seen.withLock { $0.append(DispatchQoS.QoSClass(rawValue: qos_class_self())) }
        FolderTree().walk(root, visit)
    }
}
