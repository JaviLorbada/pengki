import Synchronization
import System
@testable import PengkiKit

/// The mount points a test says, or a failure to list them.
final class FakeMounts: MountPointsReading {
    private let points: Mutex<Result<[String], Errno>>
    /// How many more times nothing is mounted, before the points show.
    private let hiddenReads = Mutex(0)

    init(_ points: String...) {
        self.points = Mutex(.success(["/"] + points))
    }

    /// Mounts a disk at `point`, which shows only after `reads` more looks.
    func mount(at point: String, afterReads reads: Int = 0) {
        self.hiddenReads.withLock { $0 = reads }
        self.points.withLock { $0 = .success(["/", point]) }
    }

    func fail() {
        self.points.withLock { $0 = .failure(.ioError) }
    }

    func mountPoints() throws(Errno) -> [String] {
        let isHidden = self.hiddenReads.withLock { reads in
            reads -= 1
            return reads >= 0
        }
        return try isHidden ? ["/"] : self.points.withLock { $0 }.get()
    }
}
