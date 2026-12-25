import Observation
import PengkiKit
import SwiftUI

/// A clean from the question to the end: quitting Xcode and Simulator when
/// an item needs them closed, asking first when nothing can be put back,
/// moving to the Trash or deleting, Put Back, and cleaning parts of an item.
/// It keeps what this session cleaned and the notices that follow.
@MainActor
@Observable
final class CleaningModel: Cleaning, CleaningTotals {
    /// Clean by moving to the Trash, so anything can be put back; off
    /// deletes for good. Starts as the preferences say; the overview's
    /// toggle changes it for this session. Always on where this build may
    /// not delete for good, whatever was chosen or saved.
    var moveToTrash: Bool {
        get { self.choosesTrash || !self.scan.deletesForGood }
        set { self.choosesTrash = newValue }
    }

    /// What was chosen, here or in the preferences.
    private var choosesTrash: Bool
    /// A clean waiting on an answer, which the window asks.
    private(set) var pendingClean: PendingClean?
    /// What the window says after a clean that left something alone.
    private(set) var cleanNotice: CleanNotice?
    private(set) var trashedThisSession: Int64 = 0
    private(set) var deletedThisSession: Int64 = 0
    /// Each item's last parts clean, which the inspector reports and can put
    /// back from the Trash.
    private(set) var partsCleans: [Item: PartsClean] = [:]
    /// What the clean asked for can't take in this build, to say once it's done.
    @ObservationIgnored private var stayed: [LeftAlone] = []
    private let scan: any ScanRows
    private let marks: any Marking
    private let apps: any RunningApps

    init(scan: any ScanRows, marks: any Marking, apps: any RunningApps, moveToTrash: Bool) {
        self.scan = scan
        self.marks = marks
        self.apps = apps
        self.choosesTrash = moveToTrash
    }

    /// How the Trash toggle and Settings offer the choice.
    var trashChoice: TrashChoice {
        TrashChoice(isFixed: !self.scan.deletesForGood)
    }

    var isCleaning: Bool {
        self.scan.isCleaning
    }

    /// The question was answered by closing it: nothing happens.
    func dismissPendingClean() {
        self.pendingClean = nil
    }

    func dismissCleanNotice() {
        self.cleanNotice = nil
    }

    /// A new scan: the last parts cleans no longer match the rows.
    func reset() {
        self.partsCleans = [:]
    }

    func lastPartsClean(of item: Item) -> PartsClean? {
        self.partsCleans[item]
    }
}

// MARK: Asking

extension CleaningModel {
    /// Starts cleaning `items`: asks to quit Xcode and Simulator when an Xcode
    /// item needs them closed, and asks to confirm anything that can't be put back.
    func requestClean(_ items: [Item]) async {
        guard !self.scan.isScanning, !self.isCleaning else {
            return
        }

        let live = items.filter { self.scan.rows[$0]?.isLive ?? false }
        let items = live.filter { self.scan.deletesForGood || !$0.cleanedByItsTool }
        self.stayed = live.filter { !items.contains($0) }
            .map { LeftAlone(item: $0, lines: [ProtectedHome.skipped($0)]) }
        guard !items.isEmpty else {
            self.show(.leftAlone(self.stayed))
            return
        }

        await self.apps.refresh()
        let open = self.apps.open
        if items.contains(where: \.needsXcodeClosed), !open.isEmpty {
            self.pendingClean = PendingClean(items: items, stage: .quitApps(open), rows: self.scan.rows)
        } else {
            self.confirmOrClean(items)
        }
    }

    /// Starts cleaning the ticked parts of `item`. Parts that need Xcode
    /// closed ask to quit it and Simulator, as the whole item does; the rest
    /// can go while Xcode is open, after a question when Xcode builds into
    /// the item, since it may have the project open.
    func requestCleanParts(of item: Item) async {
        guard !self.scan.isScanning, !self.isCleaning, self.scan.rows[item]?.isLive == true else {
            return
        }

        let parts = self.marks.markedParts(of: item)
        guard !parts.isEmpty else {
            return
        }

        await self.apps.refresh()
        let open = self.apps.open
        if parts.contains(where: { $0.needsXcodeClosed(in: item) }), !open.isEmpty {
            self.pendingClean = self.partsQuestion(parts, of: item, stage: .quitApps(open))
        } else {
            self.confirmOrClean([item], parts: parts)
        }
    }

    /// Quits Xcode and Simulator, then goes on with the clean.
    func quitAppsAndClean(_ pending: PendingClean) async {
        self.pendingClean = nil
        guard case let .quitApps(apps) = pending.stage else {
            return
        }

        // Nothing quits for a question a scan has outdated.
        guard pending.matches(self.scan.rows) else {
            self.show(.rowsTaken)
            return
        }
        guard await self.apps.quit(apps) else {
            self.cleanNotice = .notQuit(apps)
            return
        }

        // Quitting waits for unsaved work, and a scan can end meanwhile.
        guard pending.matches(self.scan.rows) else {
            self.show(.rowsTaken)
            return
        }

        self.confirmOrClean(pending.items, parts: pending.parts, afterAlert: true)
    }

    /// Goes on with the items, or the parts, that don't need Xcode closed.
    func cleanSkippingXcodeItems(_ pending: PendingClean) {
        self.pendingClean = nil
        guard let others = pending.others else {
            return
        }
        guard pending.matches(self.scan.rows, for: others.items) else {
            self.show(.rowsTaken)
            return
        }

        self.confirmOrClean(others.items, parts: others.parts, afterAlert: true)
    }

    /// Cleans what the question asked about, or nothing when a scan has
    /// changed the rows since.
    func confirmClean(_ pending: PendingClean) async {
        self.pendingClean = nil
        guard pending.matches(self.scan.rows) else {
            self.show(.rowsTaken)
            return
        }

        if let item = pending.items.first, !pending.parts.isEmpty {
            await self.performClean(pending.parts, of: item)
        } else {
            await self.performClean(pending.items)
        }
    }

    /// Whether these items need a yes first: everything does when deleting
    /// for good, and Simulators and Homebrew always, since their tools delete
    /// them. Parts of what Xcode builds into do while Xcode is open, which
    /// may have the project open, and a clean that takes a folder kept for
    /// its git repository always does.
    func needsConfirmation(_ items: [Item], parts: Set<ItemPart> = []) -> Bool {
        !self.moveToTrash || items.contains(where: \.cleanedByItsTool)
            || (!parts.isEmpty && self.apps.running.contains(.xcode) && items.contains(where: \.xcodeBuildsInto))
            || items.contains { self.scan.rows[$0]?.cleanTakesKeptFolder(parts) ?? false }
    }

    /// - Parameter afterAlert: an alert is closing, so give it a moment
    ///   before showing the next one.
    private func confirmOrClean(_ items: [Item], parts: Set<ItemPart> = [], afterAlert: Bool = false) {
        if self.needsConfirmation(items, parts: parts) {
            Task {
                if afterAlert {
                    try? await Task.sleep(for: .milliseconds(300))
                }
                if let item = items.first, !parts.isEmpty {
                    self.pendingClean = self.partsQuestion(parts, of: item, stage: .confirm)
                } else {
                    self.pendingClean = PendingClean(items: items, stage: .confirm, rows: self.scan.rows)
                }
            }
        } else if let item = items.first, !parts.isEmpty {
            Task {
                await self.performClean(parts, of: item)
            }
        } else {
            Task {
                await self.performClean(items)
            }
        }
    }

    /// The question about cleaning `parts` of `item`.
    private func partsQuestion(_ parts: Set<ItemPart>, of item: Item, stage: PendingClean.Stage) -> PendingClean {
        CleanPrompt.partsQuestion(
            parts,
            of: item,
            in: self.scan.rows[item]?.result,
            xcodeOpen: self.apps.running.contains(.xcode),
            stage: stage,
        )
    }
}

// MARK: Cleaning

extension CleaningModel {
    private func performClean(_ items: [Item]) async {
        guard let cleaner = self.scan.beginCleaning() else {
            self.show(.rowsTaken)
            return
        }

        let mode: CleanMode = self.moveToTrash ? .trash : .delete
        var leftAlone = self.stayed
        var gone: [String] = []

        for item in items {
            guard let row = self.scan.rows[item], row.isLive, var result = row.result else {
                continue
            }

            // Xcode may have been opened since the question was asked.
            if item.needsXcodeClosed {
                await self.apps.refresh()
                if !self.apps.running.isEmpty {
                    leftAlone.append(LeftAlone(item: item, lines: ["Skipped \(item.name): \(self.apps.sentence)"]))
                    continue
                }
            }
            self.scan.startCleaning(item, kilobytes: nil)
            let outcome = await self.countingDown(item) { await cleaner.clean(result, mode: mode, progress: $0) }
            leftAlone.append(LeftAlone(item: item, lines: outcome.warnings))
            // What something else removed since the scan is off the row, and doesn't count.
            if !outcome.gone.isEmpty {
                let ticked = self.marks.markedParts(of: item)
                self.marks.cleaned(ticked.filter { result.isGone($0, among: outcome.gone) }, of: item)
                result = result.removing(gone: outcome.gone)
                self.scan.finishCleaningParts(item, left: result)
            }
            // Some folders went and others didn't: those stay on the row.
            if let some = PartsCleanOutcome(outcome, of: result) {
                self.finish(PartsClean(outcome: some, before: result), of: item)
                self.marks.cleaned(item)
                continue
            }
            // All of it was gone: nothing is left, which the notice says.
            if outcome.foundNothing {
                self.scan.finishCleaningParts(item, left: result.removing(Set(result.parts)))
                self.marks.cleaned(item)
                self.marks.cleaned(self.marks.markedParts(of: item), of: item)
                gone.append("\(item.name): already gone, so there was nothing to clean.")
                continue
            }
            let removedSomething = !outcome.removed.isEmpty || outcome.toolSucceeded == true
            self.scan.finishCleaning(item, outcome: removedSomething ? outcome : nil)
            if removedSomething {
                withAnimation(Motion.animation(.easeInOut(duration: 0.4))) { self.marks.cleaned(item) }
                // What a parts clean put in the Trash went with the rest.
                self.partsCleans[item] = nil
                if outcome.canPutBack {
                    self.trashedThisSession += result.kilobytes
                } else {
                    self.deletedThisSession += result.kilobytes
                }
            }
        }

        self.scan.endCleaning(warnings: leftAlone.flatMap(\.lines))
        self.show(.leftAlone(leftAlone, gone: gone))
    }

    private func performClean(_ parts: Set<ItemPart>, of item: Item) async {
        // Before anything waits, so no scan can change the row meanwhile.
        guard let cleaner = self.scan.beginCleaning() else {
            self.show(.rowsTaken)
            return
        }
        guard let row = self.scan.rows[item], row.isLive, let result = row.result else {
            self.scan.endCleaning(warnings: [])
            return
        }

        // Xcode may have been opened since the question was asked.
        if parts.contains(where: { $0.needsXcodeClosed(in: item) }) {
            await self.apps.refresh()
            if !self.apps.running.isEmpty {
                self.scan.endCleaning(warnings: [])
                self.cleanNotice = .appsOpen(self.apps.running)
                return
            }
        }

        let mode: CleanMode = self.moveToTrash ? .trash : .delete
        self.scan.startCleaning(item, kilobytes: parts.reduce(0) { $0 + result.kilobytes(of: $1) })
        let outcome = await self.countingDown(item) {
            await cleaner.clean(parts, of: result, mode: mode, progress: $0)
        }
        self.finish(PartsClean(outcome: outcome, before: result), of: item)
        self.scan.endCleaning(warnings: outcome.outcome.warnings)
        let gone = outcome.outcome.foundNothing && !outcome.gone.isEmpty
            ? [
                "\(item.name): \(CleanPrompt.partsSummary(outcome.gone, in: item)) already gone, "
                    + "so there was nothing to clean.",
            ]
            : []
        self.show(.leftAlone([LeftAlone(item: item, lines: outcome.outcome.warnings)], gone: gone))
    }

    /// Takes the parts that went off `item`'s row and counts them.
    private func finish(_ partsClean: PartsClean, of item: Item) {
        self.scan.finishCleaningParts(item, left: partsClean.left)
        withAnimation(Motion.animation(.easeInOut(duration: 0.4))) {
            self.marks.cleaned(partsClean.listed.union(partsClean.outcome.gone), of: item)
        }
        if !partsClean.parts.isEmpty {
            if partsClean.canPutBack {
                self.trashedThisSession += partsClean.kilobytes
            } else {
                self.deletedThisSession += partsClean.kilobytes
            }
            self.partsCleans[item] = partsClean
        }
    }

    /// Runs a clean with `item`'s row counting down as it reports. The
    /// removal reports from several threads; the row shows the latest count
    /// about ten times a second.
    private func countingDown<Outcome>(
        _ item: Item,
        _ clean: (@escaping @Sendable (Int64) -> Void) async -> Outcome,
    ) async -> Outcome {
        let (removed, reporter) = AsyncStream.makeStream(of: Int64.self, bufferingPolicy: .bufferingNewest(1))
        let counter = Task {
            for await bytes in removed {
                self.scan.cleaningProgress(item, removedBytes: bytes)
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
        let outcome = await clean { reporter.yield($0) }
        reporter.finish()
        counter.cancel()
        return outcome
    }

    /// Shows `notice`, when it has something to say.
    private func show(_ notice: CleanNotice) {
        guard !notice.isEmpty else {
            return
        }

        self.cleanNotice = notice
    }
}

// MARK: Put Back

extension CleaningModel {
    /// Moves what cleaning `item` put in the Trash back where it was. It
    /// takes the rows as a clean does, so it waits for none and none for it.
    func putBack(_ item: Item) async {
        guard let row = self.scan.rows[item], row.canPutBack, let outcome = row.outcome,
              let cleaner = self.scan.beginCleaning()
        else {
            return
        }

        let result = await cleaner.putBack(outcome)
        if !result.failed.isEmpty, !result.restored.isEmpty, let before = row.result {
            // Only some came back: they are on the row, and the rest can be tried again.
            let clean = PartsClean(outcome: PartsCleanOutcome(whole: outcome, of: before), before: before)
            let back = clean.restoring(result, into: clean.left)
            self.scan.finishCleaningParts(item, left: back)
            self.trashedThisSession = max(0, self.trashedThisSession - (back.kilobytes - clean.left.kilobytes))
            self.partsCleans[item] = clean.left(after: result)
        } else if !result.restored.isEmpty {
            self.scan.putBack(item)
            self.trashedThisSession = max(0, self.trashedThisSession - row.kilobytes)
        }
        self.scan.endCleaning(warnings: [])
        self.show(.notPutBack(result.failed.map(self.scan.tilde)))
    }

    /// Moves what the last parts clean of `item` put in the Trash back where it was.
    func putBackParts(of item: Item) async {
        guard let partsClean = self.partsCleans[item], partsClean.canPutBack, let result = self.scan.rows[item]?.result,
              let cleaner = self.scan.beginCleaning()
        else {
            return
        }

        let putBack = await cleaner.putBack(partsClean.outcome.outcome)
        let whole = partsClean.restoring(putBack, into: result)
        self.scan.putBackParts(item, whole: whole)
        self.trashedThisSession = max(0, self.trashedThisSession - (whole.kilobytes - result.kilobytes))
        // What couldn't come back can be tried again.
        self.partsCleans[item] = partsClean.left(after: putBack)
        self.scan.endCleaning(warnings: [])
        self.show(.notPutBack(putBack.failed.map(self.scan.tilde)))
    }
}
