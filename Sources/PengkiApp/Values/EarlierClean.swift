import PengkiKit

/// What was cleaned from an item before it was last measured, and is still
/// to put back. Its sizes are of an older scan, so they never go into the
/// item's row: once something of it comes back, the item is measured again.
struct EarlierClean: Identifiable {
    /// The later it was set apart, the higher.
    let id: Int
    /// What each clean moved to the Trash, less what came back since.
    private(set) var outcomes: [CleanOutcome]
    /// Each folder's size, by its path; none for folders Xcode didn't make,
    /// which a scan doesn't measure.
    let sizes: [String: Int64]

    /// Where its folders were.
    var folders: [String] {
        self.outcomes.flatMap { $0.removed.map(\.original) }
    }

    /// "Moved 2 folders to the Trash earlier, 25.2 GB."
    var sentence: String {
        let count = self.folders.count
        let moved = "Moved \(count == 1 ? "1 folder" : "\(count) folders") to the Trash earlier"
        return self.sizes.isEmpty
            ? "\(moved)."
            : "\(moved), \(SizeText.of(kilobytes: self.kilobytes(of: self.folders)))."
    }

    func kilobytes(of folders: [String]) -> Int64 {
        folders.reduce(0) { $0 + (self.sizes[$1] ?? 0) }
    }

    /// Whether one of its folders held one of `other`'s, as DerivedData holds
    /// a project's: put back first, `other` would stand in its way. Those that
    /// were `tried` and couldn't come back hold nothing up.
    func holds(_ other: EarlierClean, tried: Set<CleanOutcome.Removed>) -> Bool {
        self.outcomes.flatMap(\.removed).contains { removed in
            !tried.contains(removed) && other.folders.contains { $0.hasPrefix("\(removed.original)/") }
        }
    }

    /// What is still to put back after `putBack`; nil when all of it came
    /// back or left the Trash.
    func left(after putBack: PutBackOutcome) -> EarlierClean? {
        let done = Set(putBack.restored + putBack.missing)
        var left = self
        for index in left.outcomes.indices {
            left.outcomes[index].removed.removeAll { done.contains($0.original) }
        }
        left.outcomes.removeAll(where: \.removed.isEmpty)
        return left.outcomes.isEmpty ? nil : left
    }
}

extension EarlierClean {
    /// "34 MB from earlier can be put back", of all of `cleans`, or how many
    /// folders when the size of one isn't known; nil without any.
    static func note(_ cleans: [EarlierClean]) -> String? {
        guard !cleans.isEmpty else {
            return nil
        }

        let isSized = cleans.allSatisfy { clean in clean.folders.allSatisfy { clean.sizes[$0] != nil } }
        let kilobytes = cleans.reduce(0) { $0 + $1.kilobytes(of: $1.folders) }
        let folders = cleans.reduce(0) { $0 + $1.folders.count }
        let what = isSized ? SizeText.of(kilobytes: kilobytes) : folders == 1 ? "1 folder" : "\(folders) folders"
        return "\(what) from earlier can be put back"
    }

    /// The whole of `row`'s item; nil when that isn't in the Trash.
    init?(_ row: ScanRow, id: Int) {
        guard row.canPutBack, let outcome = row.outcome, let result = row.result else {
            return nil
        }

        // DerivedData goes as one folder, whose size is the item's.
        let whole = result.paths.count == 1 ? result.paths.first.map { [$0: result.kilobytes] } : nil
        self.init(id: id, outcomes: [outcome], sizes: result.folderKilobytes ?? whole ?? [:])
    }

    /// Some parts of an item; nil when they aren't in the Trash.
    init?(_ parts: PartsClean, id: Int) {
        guard parts.canPutBack else {
            return nil
        }

        let removed = Set(parts.outcome.outcome.removed.map(\.original))
        let sizes = parts.parts.compactMap { part in
            parts.outcome.paths[part]?.first(where: removed.contains).map { ($0, parts.before.kilobytes(of: part)) }
        }
        self.init(id: id, outcomes: [parts.outcome.outcome], sizes: Dictionary(sizes) { first, _ in first })
    }

    /// Folders Xcode didn't make.
    init(_ clean: UnrecognizedClean, id: Int) {
        self.init(id: id, outcomes: clean.taken.map(\.outcome), sizes: [:])
    }
}
