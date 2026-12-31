import Foundation
import PengkiKit

extension ScanRow {
    /// Each of the item's folders and shared caches, by the names the
    /// inspector gives them, or the item itself when it is one folder of no
    /// project, or none, or when an older scan didn't measure each folder.
    /// Nothing while it has nothing to clean. Until a scan has measured it, what
    /// the last one found, so the list keeps its place while Pengki scans.
    func bigThings(running: Set<DeveloperApp>, now: Date, staleDays: Int) -> [BigThing] {
        let row = self.untilMeasured
        guard row.hasPartsToClean || row.showsPrevious, let result = row.shownResult, result.hasPartsToList else {
            return []
        }
        guard result.hasSingleParts else {
            let lastUse = LastUse(row: row, running: running, now: now, unusedAfter: staleDays)
            return [BigThing(
                place: .item(self.item, nil),
                name: self.item.name,
                kilobytes: result.kilobytes,
                freedKilobytes: result.kilobytes,
                lastUse: lastUse.text,
                recency: lastUse.recency,
                status: StatusColor(lastUse: lastUse.recency),
            )]
        }

        let names = self.item.cleansByFolder
            ? PartsListView.folderNames(result.listedPaths, worktrees: result.worktrees)
            : [:]
        return result.singleParts.map { part in
            let lastUse = LastUse(part: part, of: result, running: running, now: now, unusedAfter: staleDays)
            let kilobytes = result.kilobytes(of: part)
            return BigThing(
                place: .item(self.item, part),
                name: part.name(in: result, folderNames: names),
                detail: self.item.name,
                kilobytes: kilobytes,
                freedKilobytes: kilobytes,
                lastUse: lastUse.text,
                recency: lastUse.recency,
                status: StatusColor(lastUse: lastUse.recency),
            )
        }
    }
}

extension ScanRow {
    /// The row with what the last scan found also while this one measures it,
    /// as before its turn.
    private var untilMeasured: ScanRow {
        var row = self
        if row.state == .measuring {
            row.state = .waiting
        }
        return row
    }
}

extension ItemResult {
    /// Whether its parts are listed, rather than the item as one.
    fileprivate var hasSingleParts: Bool {
        self.derivedData != nil
            || (self.folderKilobytes != nil && (self.paths.count > 1 || self.item.isInProjects))
    }

    /// Whether it has something to list: also folders that don't count yet.
    var hasPartsToList: Bool {
        !self.isEmpty || self.uncounted?.isEmpty == false
    }

    /// Its parts, with each folder in DerivedData's rest on its own, or the
    /// rest as one when an older scan didn't say what each takes.
    fileprivate var singleParts: [ItemPart] {
        guard let derivedData else {
            return self.listedPaths.map { .folder($0) }
        }

        let other = derivedData.otherFolders.map { $0.keys.map { ItemPart.folder($0) } } ?? [.other]
        return [.compilationCache, .moduleCache] + other + derivedData.projects.map { .folder($0.folder) }
    }
}

extension ItemPart {
    /// What tells it from the item's others: a project, a build folder's
    /// project, or the folder's own name. A cache of packages with no others
    /// goes by the item's.
    func name(in result: ItemResult, folderNames: [String: String]) -> String {
        guard case let .folder(path) = self,
              result.derivedData?.projects.contains(where: { $0.folder == path }) != true
        else {
            return self.listName(in: result)
        }

        return result.isOnePackageCache
            ? result.item.questionName(leads: true)
            : folderNames[path] ?? URL(fileURLWithPath: path).lastPathComponent
    }
}
