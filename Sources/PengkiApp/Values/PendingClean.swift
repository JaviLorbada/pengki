import Foundation
import PengkiKit

/// A clean waiting on an answer: quit Xcode first, or confirm.
struct PendingClean: Identifiable {
    enum Stage {
        case quitApps([DeveloperApp])
        case confirm
    }

    let id = UUID()
    let items: [Item]
    let stage: Stage
    /// What the scan had found for the items when the question was made.
    let asked: [Item: ItemResult]
    /// What the clean would take, as the scan measured it: the items, or
    /// just the parts.
    let kilobytes: Int64
    /// Parts of the item to clean instead of the whole of it.
    let parts: Set<ItemPart>
    /// Folders Xcode didn't make to clean too, or on their own.
    let folders: [CheckedFolder]
    /// What the question calls those parts: "DerivedData for Atlas",
    /// "App-1/.build and App-2/.build", "5 .build folders".
    let partsSubject: String
    /// Whether that subject takes "go" rather than "goes".
    let partsPlural: Bool
    /// Those of them that need Xcode closed, by name.
    let blockedPartNames: [String]
    /// Asked while Xcode is open, which may have the project open.
    let xcodeOpen: Bool
    /// The project to close in Xcode, for one part; empty for several.
    let xcodeName: String
    /// What goes with the kept folders the clean takes: "Ledger/.build
    /// holds a git repository, Tool: its edits and commits go too."
    let keptNote: String
    /// That a build may be running in the folders it takes that had just
    /// changed: "It changed 20 minutes ago, so …"
    let recentNote: String
    /// What it says of the folders it takes that hold an Xcode archive, which
    /// `partsSubject` leaves out; nil when it takes none.
    let archiveNote: ArchiveNote?
    /// Where it goes; nil goes by the window's toggle when it is answered.
    let mode: CleanMode?

    init(
        items: [Item],
        stage: Stage,
        asked: [Item: ItemResult] = [:],
        kilobytes: Int64 = 0,
        parts: Set<ItemPart> = [],
        folders: [CheckedFolder] = [],
        partsSubject: String = "",
        partsPlural: Bool = false,
        blockedPartNames: [String] = [],
        xcodeOpen: Bool = false,
        xcodeName: String = "",
        keptNote: String = "",
        recentNote: String = "",
        archiveNote: ArchiveNote? = nil,
        mode: CleanMode? = nil,
    ) {
        self.items = items
        self.stage = stage
        self.asked = asked
        self.kilobytes = kilobytes
        self.parts = parts
        self.folders = folders
        self.partsSubject = partsSubject
        self.partsPlural = partsPlural
        self.blockedPartNames = blockedPartNames
        self.xcodeOpen = xcodeOpen
        self.xcodeName = xcodeName
        self.keptNote = keptNote
        self.recentNote = recentNote
        self.archiveNote = archiveNote
        self.mode = mode
    }

    /// What of it can be cleaned with Xcode and Simulator open: some of the
    /// items, or some of the parts and the folders Xcode didn't make; nil
    /// when none of it can.
    var others: (items: [Item], parts: Set<ItemPart>)? {
        if let item = self.items.first, !self.takesWholeItems {
            let parts = self.parts.filter { !$0.needsXcodeClosed(in: item) }
            return parts.isEmpty && self.folders.allSatisfy(\.stays) ? nil : (self.items, parts)
        }
        let items = self.items.filter { !$0.needsXcodeClosed }
        return items.isEmpty ? nil : (items, [])
    }

    /// Whether it cleans the items whole, rather than what was ticked in one.
    var takesWholeItems: Bool {
        self.parts.isEmpty && self.folders.isEmpty
    }

    /// Whether it asks to quit Xcode or Simulator, rather than for the yes.
    var asksToQuit: Bool {
        if case .quitApps = self.stage {
            true
        } else {
            false
        }
    }

    /// Whether some of it is deleted for good, not moved to the Trash, where
    /// folders Xcode didn't make, or with an archive, always go.
    func deletes(moveToTrash: Bool) -> Bool {
        !moveToTrash && (self.takesWholeItems || !self.parts.isEmpty) && self.archiveNote?.isAll != true
    }

    /// Whether some of it can't be put back: what is deleted, and what
    /// simctl and brew remove whatever the mode.
    func takesForGood(moveToTrash: Bool) -> Bool {
        let byItsTool = self.takesWholeItems && self.items.contains(where: \.cleanedByItsTool)
        return byItsTool || self.deletes(moveToTrash: moveToTrash)
    }

    /// Whether some of it can be cleaned with Xcode and Simulator open.
    var hasOthers: Bool {
        self.others != nil
    }

    /// Whether `rows` still hold what the question asked about, for all its
    /// items or just `items`. A scan since then may have found what it never
    /// named.
    func matches(_ rows: [Item: ScanRow], for items: [Item]? = nil) -> Bool {
        (items ?? self.items).allSatisfy { rows[$0]?.result == self.asked[$0] }
    }
}

extension PendingClean {
    /// The question about cleaning `items` whole, as big as their `rows`.
    /// - Parameter tilde: writes a path with a `~` for the home.
    init(
        items: [Item],
        stage: Stage,
        rows: [Item: ScanRow],
        mode: CleanMode? = nil,
        tilde: (String) -> String = \.self,
    ) {
        let results = items.compactMap { rows[$0]?.result }
        self.init(
            items: items,
            stage: stage,
            asked: Dictionary(results.map { ($0.item, $0) }) { first, _ in first },
            kilobytes: items.compactMap { rows[$0]?.kilobytes }.reduce(0, +),
            keptNote: KeptNote(wholes: results, tilde: tilde).text,
            mode: mode,
        )
    }
}
