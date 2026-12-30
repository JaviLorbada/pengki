import PengkiKit
import Synchronization
import System

/// The disks a test mounts.
final class FakeMounts: MountPointsReading {
    private let points = Mutex(["/"])

    func mount(at point: String) {
        self.points.withLock { $0.append(point) }
    }

    func mountPoints() -> [String] {
        self.points.withLock { $0 }
    }
}
