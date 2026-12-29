public import System

/// The folders where disks are mounted: volumes, disk images and network
/// shares.
public protocol MountPointsReading: Sendable {
    /// Every one on this Mac, resolved.
    func mountPoints() throws(Errno) -> [String]
}
