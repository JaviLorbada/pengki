import Observation
import PengkiKit

/// `CleaningModel`'s part for the folders Xcode didn't make: the search of
/// the ticked ones for git repositories before the question, moving them to
/// the Trash, and Put Back. Only `CleaningModel` uses it.
@MainActor
@Observable
final class UnrecognizedCleaning {
    /// The folders cleaned since the scan, to put back.
    private(set) var cleans: [Item: UnrecognizedClean] = [:]
    /// The search of ticked folders, before the question.
    private var check: Task<[CheckedFolder], Never>?
    /// Whether that search is still on, rather than waiting to ask.
    private var isSearching = false
    private let scan: any ScanRows
    private let marks: any Marking

    init(scan: any ScanRows, marks: any Marking) {
        self.scan = scan
        self.marks = marks
    }

    /// `item` is measured again, and its row lists what is there now: gives
    /// up what was cleaned of it, for `EarlierCleans` to keep.
    func takeCleans(of item: Item) -> UnrecognizedClean? {
        self.cleans.removeValue(forKey: item)
    }

    /// Whether ticked folders are being searched for git repositories.
    var isChecking: Bool {
        self.check != nil
    }

    func stopChecking() {
        self.check?.cancel()
    }

    /// A clean starts: a search still on stops, and asks nothing. One that
    /// is over waits for the clean instead.
    func cleanStarts() {
        if self.isSearching {
            self.stopChecking()
        }
    }

    /// The ticked folders of `item` with what a search of each found, by
    /// name; nil when it was stopped, as another tick, a clean or a scan does.
    /// - Parameter turn: waits until they can be asked about, once searched.
    func checked(of item: Item, turn: @escaping () async -> Void) async -> [CheckedFolder]? {
        let marked = self.marks.markedFolders(of: item)
        guard !marked.isEmpty else {
            return []
        }

        self.isSearching = true
        let check = Task {
            let checked = await self.scan.checked(marked)
            self.isSearching = false
            await turn()
            return checked
        }
        // Other ticks need another answer, or none.
        let ticks = Task {
            for await ticked in Observations({ self.marks.markedFolders(of: item) }) where ticked != marked {
                check.cancel()
            }
        }
        defer { ticks.cancel() }
        self.check = check
        let checked = await check.value
        self.check = nil
        let stands = !check.isCancelled && !self.scan.isScanning && !self.scan.isCleaning
            && self.marks.markedFolders(of: item) == marked
        return stands ? checked : nil
    }

    /// Takes folders something else removed off `item`'s list, unless a scan
    /// or a clean has the rows.
    func takeOffTheList(_ gone: [UnrecognizedFolder], of item: Item) {
        guard !gone.isEmpty, let result = self.scan.rows[item]?.result, self.scan.beginCleaning() != nil else {
            return
        }

        self.scan.finishCleaningParts(item, left: gone.reduce(result) { $0.removing($1) }, took: 0)
        for folder in gone {
            self.marks.cleaned(folder, of: item)
        }
        self.scan.endCleaning(warnings: [])
    }

    /// Moves `folders` to the Trash, one by one, and takes each that went
    /// off `item`'s list; gives the warnings about the others, and a line
    /// for each that was gone. They count in no total: a scan doesn't
    /// measure them.
    func clean(
        _ folders: [CheckedFolder],
        of item: Item,
        with cleaner: any Cleaner,
    ) async -> (warnings: [String], gone: [String]) {
        var taken: [(folder: UnrecognizedFolder, outcome: CleanOutcome)] = []
        var warnings: [String] = []
        var gone: [String] = []
        guard var left = self.scan.rows[item]?.result else {
            return (warnings, gone)
        }

        // Each is looked all through again first. Nothing the scan measured goes.
        self.scan.startCleaning(item, kilobytes: 0, uncounted: 0)
        for checked in folders {
            let folder = checked.folder
            let outcome = await cleaner.clean(folder, of: left, told: checked.check)
            warnings += outcome.warnings
            if outcome.canPutBack {
                taken.append((folder, outcome))
            }
            if outcome.foundNothing {
                gone.append(checked.goneLine)
            }
            if outcome.canPutBack || outcome.foundNothing {
                left = left.removing(folder)
                self.marks.cleaned(folder, of: item)
            }
        }
        self.scan.finishCleaningParts(item, left: left, took: 0)
        if !taken.isEmpty {
            // Beside those an earlier clean took, which can still come back.
            self.cleans[item] = UnrecognizedClean(taken: (self.cleans[item]?.taken ?? []) + taken)
        }
        return (warnings, gone)
    }

    /// Moves the folders cleaned from `item` back, and says which came; nil
    /// when there was nothing to do.
    func putBack(of item: Item) async -> PutBackOutcome? {
        guard let clean = self.cleans[item], let cleaner = self.scan.beginCleaning() else {
            return nil
        }

        var left: [(folder: UnrecognizedFolder, outcome: CleanOutcome)] = []
        var result = PutBackOutcome()
        for (folder, outcome) in clean.taken {
            let putBack = await cleaner.putBack(outcome)
            result = result.adding(putBack)
            if putBack.restored.isEmpty {
                left.append((folder, outcome))
            } else if let current = self.scan.rows[item]?.result {
                self.scan.putBackParts(item, whole: current.restoring(folder))
            }
        }
        self.cleans[item] = left.isEmpty ? nil : UnrecognizedClean(taken: left)
        self.scan.endCleaning(warnings: [])
        return result
    }
}
