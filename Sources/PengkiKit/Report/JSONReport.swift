import Foundation

/// The report as `pengki --json` prints it, for scripts and coding agents.
/// Its fields are a promise to whoever reads them, and `docs/guide.md`
/// explains each one: a new field keeps `version`, and one that goes or
/// means something else counts it up. The words for people, `name`,
/// `lookedIn` and `warnings`, can change at any time.
struct JSONReport: Encodable {
    /// The project folders searched and those left out, as full paths.
    struct Projects: Encodable {
        let searched: [String]
        let missing: [String]
        let outsideHome: [String]
    }

    private struct Entry: Encodable {
        let id: Item
        let name: String
        let lookedIn: String
        let bytes: ByteCount
        let sizeKnown: Bool
        let folders: [Folder]

        init(_ result: ItemResult) {
            // An item measured whole, as DerivedData is, has one folder.
            let whole = result.paths.count == 1 ? result.kilobytes : nil
            self.id = result.item
            self.name = result.item.name
            self.lookedIn = result.location
            self.bytes = ByteCount(kilobytes: result.kilobytes, isKnown: result.sizeKnown)
            self.sizeKnown = result.sizeKnown
            self.folders = result.paths.map { path in
                Folder(
                    path: path,
                    bytes: ByteCount(
                        kilobytes: result.folderKilobytes?[path] ?? whole,
                        isKnown: result.sizeKnown,
                    ),
                )
            }
        }
    }

    private struct Folder: Encodable {
        let path: String
        let bytes: ByteCount
    }

    private let version = 1 // swiftlint:disable:this unused_declaration - Encodable writes it
    private let projectFolders: Projects
    private let items: [Entry]
    private let totalBytes: ByteCount
    private let totalKnown: Bool
    private let freeBytes: ByteCount
    private let warnings: [String]

    /// - Parameter freeBytes: nil when macOS doesn't say.
    init(projectFolders: Projects, results: [ItemResult], freeBytes: Int64?, warnings: [String]) {
        self.projectFolders = projectFolders
        self.items = results.map(Entry.init)
        self.totalKnown = results.allSatisfy(\.sizeKnown)
        self.totalBytes = ByteCount(kilobytes: results.reduce(0) { $0 + $1.kilobytes }, isKnown: self.totalKnown)
        self.freeBytes = ByteCount(freeBytes)
        self.warnings = warnings
    }

    /// Scans, and holds what the scan found once it's done.
    init(scanning engine: Engine) async {
        var folders = ProjectFolders()
        var results: [ItemResult] = []
        var warnings: [String] = []
        for await event in engine.scan() {
            switch event {
            case let .projectFolders(searched):
                folders = searched
            case let .warning(message):
                warnings.append(message)
            case let .finished(result):
                results.append(result)
            case .started,
                 .progress,
                 .done,
                 .extras,
                 .worktrees,
                 .android,
                 .agents:
                break
            }
        }
        await self.init(
            projectFolders: Projects(
                searched: folders.roots,
                missing: folders.missing.map(engine.policy.expandTilde),
                outsideHome: folders.outside.map(engine.policy.expandTilde),
            ),
            results: results,
            freeBytes: engine.availableBytes(),
            warnings: warnings,
        )
    }

    /// The text to print, its keys in alphabetical order so that two reports
    /// compare line by line.
    func text() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try String(decoding: encoder.encode(self), as: UTF8.self) + "\n"
    }
}
