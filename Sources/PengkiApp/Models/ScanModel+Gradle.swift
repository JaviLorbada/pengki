import PengkiKit

/// Moving what Gradle keeps to the Trash, and putting it back.
extension ScanModel {
    func gradleUse() async -> GradleUse {
        await self.engine?.gradleUse() ?? GradleUse(unknown: Set(GradleUser.allCases))
    }

    func moveToTrash(_ entry: AndroidEntry) async -> AndroidRemoval {
        let removal = await self.changeGradleFolders { engine, folders in
            let removal = await engine.moveToTrash(entry)
            if case .stayed = removal {
                return removal
            }

            folders.removeAll { $0.path == entry.path }
            return removal
        }
        return removal ?? .stayed(warning: "\(entry.title) stayed: \(ProductInfo.name) was busy. Try again.")
    }

    func putBack(_ trashed: [TrashedEntry]) async -> [PutBackOutcome]? {
        await self.changeGradleFolders { engine, folders in
            var outcomes: [PutBackOutcome] = []
            for one in trashed {
                var parts = one.removed
                let outcome = await engine.putBack(&parts)
                outcomes.append(outcome)
                if !outcome.restored.isEmpty {
                    folders = folders.filter { $0.path != one.entry.path } + [one.entry]
                }
            }
            folders.sort { $0.kilobytes > $1.kilobytes }
            return outcomes
        }
    }
}
