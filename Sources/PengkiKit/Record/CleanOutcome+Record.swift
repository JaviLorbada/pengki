public import Foundation

/// What a clean and a Put Back add to the record: what really went or came back.
extension CleanOutcome {
    /// This clean of `result`, nil when nothing went. simctl and brew don't say
    /// what they removed: it is what the scan found when they succeed, and
    /// nothing anyone can tell when they fail.
    public func line(of result: ItemResult, by source: CleanedLine.Source, at now: Date) -> CleanedLine? {
        let sizes = self.toolSucceeded.map { $0 ? [result.kilobytes] : [] }
            ?? self.removed.map(\.kilobytes) + (self.stopped.isEmpty ? [] : [nil])
        guard !sizes.isEmpty else {
            return nil
        }

        return CleanedLine(
            date: self.removed.first?.date ?? now,
            item: self.item,
            kilobytes: sizes.knownSum,
            atLeast: !result.sizeKnown || !self.stopped.isEmpty || self.removed.contains(where: \.atLeast),
            to: self.canPutBack ? .trash : .forGood,
            by: source,
        )
    }

    /// What `putBack` brought back, a line for each clean it was in: several
    /// can come back at once.
    public func lines(for putBack: PutBackOutcome, by source: CleanedLine.Source, at now: Date) -> [CleanedLine] {
        let restored = self.removed.filter { putBack.restored.contains($0.original) }
        let cleans = Dictionary(grouping: restored) { $0.date ?? now }.sorted { $0.key < $1.key }
        return cleans.map { date, folders in
            CleanedLine(
                date: now,
                putBack: date,
                item: self.item,
                kilobytes: folders.map(\.kilobytes).knownSum,
                atLeast: folders.contains(where: \.atLeast),
                to: .trash,
                by: source,
            )
        }
    }

    /// This clean with no amount for the folders that are, are in or hold one
    /// of `stopped`, which cleans since the same scan had taken some of.
    public func withoutSizes(of stopped: Set<String>) -> CleanOutcome {
        var outcome = self
        for (index, folder) in self.removed.enumerated() {
            let path = "\(folder.original)/"
            if stopped.contains(where: { path.hasPrefix("\($0)/") || "\($0)/".hasPrefix(path) }) {
                (outcome.removed[index].kilobytes, outcome.removed[index].atLeast) = (nil, true)
            }
        }
        return outcome
    }

    /// This clean with when each folder went and what it took: the bytes
    /// `deleted` says left the disk or, in the Trash, what the scan measured,
    /// also of a folder that isn't in the item's size. A folder nobody
    /// measured, or that couldn't be read, is unknown there, and so is one
    /// deleted with no byte counted, unless it was empty. More went of those in
    /// `uncounted` than their bytes say.
    func weighed(
        against result: ItemResult,
        deleted: [String: Int64],
        uncounted: Set<String>,
        at now: Date,
    ) -> CleanOutcome {
        let measured = { (path: String) -> Int64? in
            // An item with one folder may have only the size of the whole.
            let whole = result.paths == [path] ? result.kilobytes : nil
            let size = result.uncountedFolder(path)?.kilobytes ?? result.folderKilobytes.map { $0[path] } ?? whole
            return size == 0 && !result.sizeKnown ? nil : size
        }
        let took = { (path: String) -> Int64? in
            if let bytes = deleted[path], bytes > 0 {
                return bytes / 1024
            }
            return self.mode == .trash || measured(path) == 0 ? measured(path) : nil
        }
        var outcome = self
        for (index, folder) in self.removed.enumerated() {
            outcome.removed[index].date = now
            let kilobytes = took(folder.original)
            outcome.removed[index].kilobytes = kilobytes
            outcome.removed[index].atLeast = !result.sizeKnown || kilobytes == nil
                || uncounted.contains(folder.original)
        }
        outcome.stopped = Set((self.failed + self.skipped).filter { deleted[$0] != nil })
        return outcome
    }
}

extension [Int64?] {
    /// The sum of those known, nil when none is: unknown isn't zero.
    fileprivate var knownSum: Int64? {
        let known = self.compactMap(\.self)
        return known.isEmpty ? nil : known.reduce(0, +)
    }
}
