import PengkiKit

/// Moving an emulator, or what Gradle keeps, to the Trash, and putting it back.
extension ScanModel {
    func use(of entry: AndroidEntry) async -> AndroidUse {
        guard entry.kind != .emulator else {
            return await .emulator(self.engine?.emulatorUse(entry) ?? EmulatorUse(isRunning: nil))
        }

        return await .gradle(self.engine?.gradleUse() ?? GradleUse(unknown: Set(GradleUser.allCases)))
    }

    func moveToTrash(_ entry: AndroidEntry) async -> AndroidRemoval {
        let removal = await self.changeAndroid { engine, android in
            let removal = await engine.moveToTrash(entry)
            if case .stayed = removal {
                return removal
            }

            android.remove(entry)
            return removal
        }
        return removal ?? .stayed(warning: "\(entry.title) stayed: \(ProductInfo.name) was busy. Try again.")
    }

    func putBack(_ trashed: inout [TrashedEntry]) async -> PutBackOutcome? {
        let asked = trashed
        let change = await self.changeAndroid { engine, android in
            var outcome = PutBackOutcome()
            var left: [TrashedEntry] = []
            for one in asked {
                var parts = one.removed
                let back = await engine.putBack(&parts)
                outcome = outcome.adding(back)
                if back.failed.isEmpty {
                    if one.isWhole {
                        android.add(one.entry)
                    }
                } else if !parts.isEmpty {
                    left.append(TrashedEntry(entry: one.entry, removed: parts))
                }
            }
            return (outcome: outcome, left: left)
        }
        guard let change else {
            return nil
        }

        trashed = change.left
        return change.outcome
    }
}
