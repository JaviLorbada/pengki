import Foundation
import PengkiKit

/// What a row says of its folders that don't count: a build may be running in
/// one, or it holds an Xcode archive, so only ticking it cleans it.
extension ScanRow {
    /// What they take, once this scan measured them.
    var uncountedKilobytes: Int64 {
        guard self.state == .measured else {
            return 0
        }

        return (self.result?.uncounted ?? []).reduce(0) { $0 + $1.kilobytes }
    }

    /// Whether it has parts to tick: also when none of them counts yet.
    var hasPartsToClean: Bool {
        self.isLive || self.uncountedKilobytes > 0
    }

    /// When the newest of them changed, for a row with nothing else to clean.
    var onlyRecentChange: Date? {
        self.isLive || self.uncountedKilobytes == 0 ? nil : self.result?.uncounted?.compactMap(\.lastChange).max()
    }

    /// Whether it has nothing else to clean, and one of them holds an archive.
    var onlyHoldsArchive: Bool {
        self.uncountedKilobytes > 0 && !self.isLive && self.holdsArchive
    }

    private var holdsArchive: Bool {
        self.result?.uncounted?.contains { !$0.archives.isEmpty } ?? false
    }

    /// "1.2 GB not counted yet", or "1.2 GB more not counted yet" beside what
    /// does count. Without the "yet" when an archive keeps one from it for good.
    var uncountedNote: String? {
        guard self.uncountedKilobytes > 0 else {
            return nil
        }

        return "\(SizeText.of(kilobytes: self.uncountedKilobytes)) \(self.isLive ? "more " : "")not counted"
            + (self.holdsArchive ? "" : " yet")
    }

    /// The ones that cleaning `parts` of it takes.
    func uncountedFolders(among parts: Set<ItemPart>) -> [UncountedFolder] {
        (self.result?.uncounted ?? []).filter { parts.contains(.folder($0.path)) }
    }
}
