import Foundation
import PengkiKit
@testable import PengkiApp

/// Xcode's build folders as a scan finds them once a script has archived into
/// one: Atlas's, with the archive, which doesn't count, and Kite's, which does.
struct ArchivedBuilds {
    let atlas = "/Users/someone/Developer/Atlas/build"
    let kite = "/Users/someone/Developer/Kite/build"
    /// Made on 2026-10-19.
    private let day = Date(timeIntervalSince1970: 1_792_396_800)

    /// The item with Kite's folder, unless it takes nothing, and `archives`,
    /// by name, in Atlas's.
    func result(kite: Int64 = 3072, archives: [String] = ["App.xcarchive"]) -> ItemResult {
        ItemResult(
            item: .xcodeBuilds,
            paths: kite > 0 ? [self.kite] : [],
            kilobytes: kite,
            location: "",
            folderKilobytes: kite > 0 ? [self.kite: kite] : [:],
            uncounted: [UncountedFolder(
                path: self.atlas,
                kilobytes: 1024,
                archives: archives.map { XcodeArchive(path: "\(self.atlas)/\($0)", created: self.day) },
            )],
        )
    }
}
