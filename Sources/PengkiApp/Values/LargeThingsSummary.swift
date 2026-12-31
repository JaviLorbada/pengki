import Foundation
import PengkiKit

/// What the biggest things' screen says about the look for what else is big:
/// what it found nothing in, and where it couldn't look.
struct LargeThingsSummary {
    /// Over the list: what to do to see more, or that there is no more.
    let notes: [String]
    /// Under it: what nobody can do much about.
    let refused: String?

    /// - Parameter home: the home folder, resolved.
    init(foundNothing: Bool, missed: [MissedFolder], home: String) {
        let names = { (reason: MissedFolder.Reason) in
            Self.names(of: missed.filter { $0.reason == reason }.map(\.path), home: home)
        }
        var notes: [String] = []
        if foundNothing {
            notes.append("Pengki found nothing else over 1 GB.")
        }
        if let names = names(.wouldAsk) {
            notes.append(
                "Pengki didn't look in \(names), as macOS would ask you about each. To include them, turn on "
                    + "Full Disk Access in System Settings > Privacy & Security. Then scan again.",
            )
        }
        self.notes = notes
        self.refused = names(.refused).map { "macOS didn't let Pengki look in \($0)." }
    }

    /// Up to three, those with the shortest way to them first: of more, two and
    /// how many others there are.
    private static func names(of paths: [String], home: String) -> String? {
        let names = paths
            .map { LargeThingPlace(folder: $0, home: home).title }
            .sorted { ($0.count { $0 == "/" }, $0) < ($1.count { $0 == "/" }, $1) }
        guard names.count > 3 else {
            return names.isEmpty ? nil : names.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
        }

        let others = names.count - 2
        return names.prefix(2).joined(separator: ", ") + " and \(others) more folders"
    }
}
