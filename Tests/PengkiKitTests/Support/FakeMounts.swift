import Synchronization
import System
@testable import PengkiKit

/// The mount points a test says, or a failure to list them.
final class FakeMounts: MountPointsReading {
    private let points: Mutex<Result<[String], Errno>>

    init(_ points: String...) {
        self.points = Mutex(.success(["/"] + points))
    }

    func mount(at point: String) {
        self.points.withLock { $0 = .success(["/", point]) }
    }

    func fail() {
        self.points.withLock { $0 = .failure(.ioError) }
    }

    func mountPoints() throws(Errno) -> [String] {
        try self.points.withLock { $0 }.get()
    }
}
