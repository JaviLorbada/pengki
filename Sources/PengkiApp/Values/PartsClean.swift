import PengkiKit

/// A clean of some parts of an item, which the inspector reports and can put
/// back from the Trash.
struct PartsClean {
    let outcome: PartsCleanOutcome
    /// The item's result before, to put parts back as they were measured.
    let before: ItemResult
    /// The parts that went.
    let parts: Set<ItemPart>
    /// Those parts as the inspector lists them: the folders in DerivedData that
    /// aren't a project's are one.
    let listed: Set<ItemPart>
    /// What is left of the item.
    let left: ItemResult
    /// What went.
    let kilobytes: Int64
    /// What of it the item's size had: not a folder that doesn't count.
    let countedKilobytes: Int64
    /// "2 projects", "3 folders".
    let summary: String

    init(outcome: PartsCleanOutcome, before: ItemResult) {
        self.outcome = outcome
        self.before = before
        self.parts = outcome.cleaned
        self.left = before.removing(self.parts.union(outcome.gone))
        self.kilobytes = self.parts.reduce(0) { $0 + before.kilobytes(of: $1) }
        self.countedKilobytes = before.countedKilobytes(of: self.parts)
        self.listed = Set(self.parts.map(before.listed))
        self.summary = CleanPrompt.partsSummary(self.listed, in: before.item)
    }

    var canPutBack: Bool {
        self.outcome.outcome.canPutBack
    }

    /// What to say when all of them were gone before it got to them.
    var goneLines: [String] {
        guard self.outcome.outcome.foundNothing, !self.outcome.gone.isEmpty else {
            return []
        }

        let summary = CleanPrompt.partsSummary(Set(self.outcome.gone.map(self.before.listed)), in: self.before.item)
        return ["\(self.before.item.name): \(summary) already gone, so there was nothing to clean."]
    }

    /// The item as `current` is, with the parts `putBack` brought back.
    func restoring(_ putBack: PutBackOutcome, into current: ItemResult) -> ItemResult {
        current.restoring(self.outcome.restored(by: putBack), from: self.before)
    }

    /// What `putBack` brought back takes.
    func kilobytes(backWith putBack: PutBackOutcome) -> Int64 {
        self.outcome.restored(by: putBack).reduce(0) { $0 + self.before.kilobytes(of: $1) }
    }

    /// This clean and `earlier`, of the same item since the same scan, as one,
    /// so what either put in the Trash can come back. One that can't be put
    /// back takes no other's place.
    func including(_ earlier: PartsClean?) -> PartsClean {
        guard let earlier, earlier.canPutBack else {
            return self
        }
        guard self.canPutBack else {
            return earlier
        }

        return PartsClean(outcome: self.outcome.including(earlier.outcome), before: earlier.before)
    }

    /// The clean without what `putBack` brought back; nil when all came back.
    func left(after putBack: PutBackOutcome) -> PartsClean? {
        self.outcome.left(after: putBack).map { PartsClean(outcome: $0, before: self.before) }
    }
}
