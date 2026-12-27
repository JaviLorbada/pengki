import Foundation
import PengkiKit

extension ScanRow {
    /// Each of the item's folders and shared caches, by the names the
    /// inspector gives them, or the item itself when it is one folder of no
    /// project, or none. Nothing while it has nothing to clean.
    func bigThings(running: Set<DeveloperApp>, now: Date, staleDays: Int) -> [BigThing] {
        guard self.isLive || self.showsPrevious, let result = self.shownResult, !result.isEmpty else {
            return []
        }
        guard result.derivedData != nil || result.paths.count > 1 || self.item.isInProjects else {
            let lastUse = LastUse(row: self, running: running, now: now, unusedAfter: staleDays)
            return [BigThing(
                place: .item(self.item, nil),
                name: self.item.name,
                kilobytes: result.kilobytes,
                freedKilobytes: result.kilobytes,
                lastUse: lastUse.text,
                recency: lastUse.recency,
            )]
        }

        let names = self.item.cleansByFolder ? PartsListView.folderNames(result.paths) : [:]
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
            )
        }
    }
}

extension ItemResult {
    /// Its parts, with each folder in DerivedData's rest on its own.
    fileprivate var singleParts: [ItemPart] {
        self.parts.flatMap { part in
            part == .other ? (self.derivedData?.otherFolders ?? [:]).keys.map { .folder($0) } : [part]
        }
    }
}

extension ItemPart {
    /// What tells it from the item's others: a project, a build folder's
    /// project, or the folder's own name.
    fileprivate func name(in result: ItemResult, folderNames: [String: String]) -> String {
        guard case let .folder(path) = self,
              result.derivedData?.projects.contains(where: { $0.folder == path }) != true
        else {
            return self.listName(in: result)
        }

        return folderNames[path] ?? URL(fileURLWithPath: path).lastPathComponent
    }
}
