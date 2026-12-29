import PengkiKit

/// What VoiceOver says for an overview row: the item as the row names it,
/// then its size or what is happening to it, when it was last used, what
/// doesn't count yet, whether an earlier clean is still to put back, whether
/// it is marked, and a kept folder's warning.
struct SpokenRow {
    let row: ScanRow
    /// While deleting, how much of it is gone so far.
    let removedBytes: Int64
    let marked: Bool
    let warning: String?
    let lastUse: String?
    /// Whether something of it cleaned before the last scan can be put back.
    let hasEarlierClean: Bool

    init(
        _ row: ScanRow,
        removedBytes: Int64 = 0,
        marked: Bool,
        warning: String?,
        lastUse: String? = nil,
        hasEarlierClean: Bool = false,
    ) {
        self.row = row
        self.removedBytes = removedBytes
        self.marked = marked
        self.warning = warning
        self.lastUse = lastUse
        self.hasEarlierClean = hasEarlierClean
    }

    /// "Tool caches (3), Other tools".
    var label: String {
        "\(self.row.result?.label ?? self.row.item.name), \(self.row.item.family.name)"
    }

    /// "204.8 GB, used 3 weeks ago, not marked", or "measuring, 1 MB so
    /// far" for a row that can't be marked yet.
    var value: String {
        let marks = self.row.isLive ? (self.marked ? "marked" : "not marked") : nil
        let earlier = self.hasEarlierClean ? "some to put back" : nil
        let sentence = [self.state, self.lastUse, self.row.uncountedNote, earlier, marks]
            .compactMap(\.self)
            .joined(separator: ", ")
        return self.warning.map { "\(sentence). \($0)" } ?? sentence
    }

    private var state: String {
        switch self.row.state {
        case .waiting where self.row.showsPrevious && self.row.shownKilobytes > 0:
            "\(SizeText.of(kilobytes: self.row.shownKilobytes)), from the last scan"
        case .waiting:
            "waiting"
        case .measuring where self.row.progressBytes > 0:
            "measuring, \(SizeText.of(bytes: self.row.progressBytes)) so far"
        case .measuring:
            "measuring"
        case .notMeasured:
            "not measured"
        case .cleaning:
            "cleaning, \(SizeText.of(kilobytes: self.row.leftKilobytes(removedBytes: self.removedBytes))) left"
        case .cleaned:
            "\(SizeText.of(kilobytes: self.row.kilobytes)), \(self.row.canPutBack ? "in the Trash" : "deleted")"
        case .measured where !self.row.sizeKnown && self.row.kilobytes == 0:
            "size unknown"
        case .measured where !self.row.isLive:
            self.row.onlyRecentChange == nil ? "nothing to clean" : "nothing to clean yet"
        case .measured:
            SizeText.of(kilobytes: self.row.kilobytes)
        }
    }
}
