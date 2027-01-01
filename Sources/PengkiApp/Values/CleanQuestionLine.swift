import PengkiKit

/// One line of the question before a clean: what goes, how big it is, and
/// what comes after it.
struct CleanQuestionLine: Equatable {
    /// What comes after, dearest first, which is the order of the lines.
    enum Kind: CaseIterable {
        case download
        case rebuild
        /// The Trash can't hold it: its own tool removes it, with Move to
        /// Trash on.
        case removedByItsTool
        case nothing
        /// Folders with an Xcode archive, which no build brings back.
        case archived
        /// Folders Xcode didn't make, which no build brings back.
        case unrecognized
        /// A person's own scripts or keys in `~/.gradle`: Gradle never makes them.
        case notMadeAgain
        /// What a person keeps in an emulator: its apps and their data.
        case personalData
        /// A folder in `~/.gradle` that Pengki doesn't know.
        case unknown
    }

    let kind: Kind
    /// "DerivedData, .build folders and 3 more".
    let names: String
    /// "7 GB"; nil for folders no scan measured.
    let size: String?
}

extension CleanQuestionLine.Kind {
    /// - Parameter moveToTrash: with it off nothing can be put back, so what
    ///   a tool removes is no exception.
    init(_ item: Item, moveToTrash: Bool) {
        self = switch item.cleaningCost {
        case .download:
            .download
        case .rebuild:
            .rebuild
        case .nothing:
            moveToTrash && item.cleanedByItsTool ? .removedByItsTool : .nothing
        }
    }

    /// What it says under the names.
    var after: String {
        switch self {
        case .download:
            "Downloads again when needed"
        case .rebuild:
            "Rebuilds when needed"
        case .removedByItsTool:
            "Can't be put back, but nothing uses it"
        case .nothing:
            "Nothing to redo"
        case .archived:
            "Building doesn't bring back what's archived inside"
        case .unrecognized:
            "Not made by Xcode, so building doesn't bring back what's inside"
        case .notMadeAgain:
            "Gradle doesn't make these again"
        case .personalData:
            "Its apps and data can't be downloaded again"
        case .unknown:
            "May not come back on its own"
        }
    }

    /// The SF Symbol at the start of its line.
    var symbol: String {
        switch self {
        case .download:
            "icloud.and.arrow.down"
        case .rebuild:
            "hammer"
        case .nothing:
            "checkmark"
        case .archived,
             .removedByItsTool,
             .unrecognized,
             .notMadeAgain,
             .personalData,
             .unknown:
            "exclamationmark.triangle.fill"
        }
    }

    /// Whether its sign asks for care, in the caution status's color.
    var isCaution: Bool {
        switch self {
        case .archived,
             .removedByItsTool,
             .unrecognized,
             .notMadeAgain,
             .personalData,
             .unknown:
            true
        case .download,
             .rebuild,
             .nothing:
            false
        }
    }
}
