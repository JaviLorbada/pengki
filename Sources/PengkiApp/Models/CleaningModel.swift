import Observation
import PengkiKit
import SwiftUI

/// A clean from the question to the end: quitting Xcode and Simulator when
/// an item needs them closed, asking first when nothing can be put back,
/// moving to the Trash or deleting, Put Back, and cleaning parts of an item.
/// It keeps what this session cleaned and the notices that follow.
@MainActor
@Observable
final class CleaningModel: Cleaning {
    /// Clean by moving to the Trash, so anything can be put back; off
    /// deletes for good. Starts as the preferences say; the overview's
    /// toggle changes it for this session.
    var moveToTrash: Bool
    /// A clean waiting on an answer, which the window asks.
    private(set) var pendingClean: PendingClean?
    /// The question last answered with a yes.
    private var confirmed: PendingClean.ID?
    /// What the window says after a clean that left something alone.
    private(set) var cleanNotice: CleanNotice?
    private(set) var totals = SessionTotals()
    /// What parts cleans took from each item since the scan, which the
    /// inspector reports and can put back from the Trash.
    private(set) var partsCleans: [Item: PartsClean] = [:]
    /// What the menu bar panel's last clean got to, which its Put Back is for:
    /// not what it only asked about, nor what the window cleaned since.
    var takenForPanel: Set<Item> = []
    /// Its part for the folders Xcode didn't make.
    let unrecognized: UnrecognizedCleaning
    /// Its part for what was cleaned before the last scan.
    let earlier: EarlierCleans
    /// Its part for how far a clean is, and for quitting during one.
    let run = CleanRun()
    /// How many questions and cleans are on their way: asked for, or next
    /// after an answer.
    private var underway = 0
    let scan: any ScanRows
    private let marks: any Marking
    private let apps: any RunningApps

    init(scan: any ScanRows, marks: any Marking, apps: any RunningApps, moveToTrash: Bool) {
        self.scan = scan
        self.marks = marks
        self.apps = apps
        self.unrecognized = UnrecognizedCleaning(scan: scan, marks: marks)
        self.earlier = EarlierCleans(scan: scan)
        self.moveToTrash = moveToTrash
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

    /// A new scan: what was cleaned no longer matches the rows it brings, so
    /// what can be put back is kept apart from them.
    func reset() {
        self.scan.rows.keys.forEach(self.setApart)
    }

    /// The same for one item, about to be measured again.
    private func setApart(_ item: Item) {
        let parts = self.partsCleans.removeValue(forKey: item)
        self.earlier.keep(item, parts: parts, folders: self.unrecognized.takeCleans(of: item))
    }

    /// The parts clean the inspector tells of: while the item is measured, and
    /// once the rest of it was deleted for good. While the rest is in the
    /// Trash, that comes back first.
    func toldPartsClean(of item: Item) -> PartsClean? {
        guard let row = self.scan.rows[item], row.result != nil, row.wasMeasured, !row.canPutBack else {
            return nil
        }

        return self.partsCleans[item]
    }
}

// MARK: Asking

extension CleaningModel {
    /// Starts cleaning `items`: asks to quit Xcode and Simulator when an Xcode
    /// item needs them closed, and asks to confirm anything that can't be put back.
    /// They go where `mode` says, or by the toggle without one.
    func request(_ items: [Item], mode: CleanMode?) async {
        guard !self.scan.isScanning, !self.isCleaning else {
            return
        }

        let items = items.filter { self.scan.rows[$0]?.isLive ?? false }
        guard !items.isEmpty else {
            return
        }

        self.underway += 1
        defer { self.underway -= 1 }
        await self.apps.refresh()
        let open = self.apps.open
        if items.contains(where: \.needsXcodeClosed), !open.isEmpty {
            await self.ask(about: items) {
                PendingClean(items: items, stage: .quitApps(open), rows: self.scan.rows, mode: mode)
            }
        } else {
            self.confirmOrClean(items, mode: mode)
        }
    }

    /// Starts cleaning what is ticked in `item`: its parts, and folders
    /// Xcode didn't make, which are searched for git repositories first and
    /// always ask. Parts that need Xcode closed ask to quit it and Simulator,
    /// as the whole item does; the rest can go while Xcode is open, after a
    /// question when Xcode builds into the item, since it may have the
    /// project open. What was asked or cleaned during the search comes first.
    func requestCleanParts(of item: Item) async {
        // Once cleaned whole, its row waits for a scan or for Put Back.
        guard !self.scan.isScanning, !self.isCleaning, !self.isChecking, self.scan.rows[item]?.state == .measured,
              let folders = await self.unrecognized.checked(of: item, turn: { await self.waitToAsk() })
        else {
            return
        }

        if folders.isEmpty {
            await self.apps.refresh()
        }
        guard let row = self.scan.rows[item], row.state == .measured else {
            if !folders.isEmpty {
                self.show(.cleanedMeanwhile(item))
            }
            return
        }

        self.unrecognized.takeOffTheList(folders.filter(\.isGone).map(\.folder), of: item)
        let parts = row.hasPartsToClean ? self.marks.markedParts(of: item) : []
        guard !parts.isEmpty || !folders.isEmpty else {
            return
        }

        let open = self.apps.open
        if parts.contains(where: { $0.needsXcodeClosed(in: item) }), !open.isEmpty {
            await self.ask(about: [item]) {
                await self.scan.partsQuestion(parts, folders, of: item, apps: self.apps, stage: .quitApps(open))
            }
        } else {
            self.confirmOrClean([item], parts: parts, folders: folders)
        }
    }

    /// Quits Xcode and Simulator, then goes on with the clean.
    func quitAppsAndClean(_ pending: PendingClean) async {
        self.pendingClean = nil
        guard case let .quitApps(apps) = pending.stage else {
            return
        }

        self.underway += 1
        defer { self.underway -= 1 }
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

        self.confirmOrClean(
            pending.items, parts: pending.parts, folders: pending.folders, mode: pending.mode, afterAlert: true,
        )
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

        self.confirmOrClean(
            others.items, parts: others.parts, folders: pending.folders, mode: pending.mode, afterAlert: true,
        )
    }

    /// Cleans what the question asked about, or nothing when a scan has
    /// changed the rows since.
    func confirmClean(_ pending: PendingClean) async {
        // The sheet takes a moment to close, and its button a second click.
        guard pending.id != self.confirmed else {
            return
        }

        self.confirmed = pending.id
        self.pendingClean = nil
        guard pending.matches(self.scan.rows) else {
            self.show(.rowsTaken)
            return
        }

        if let item = pending.items.first, !pending.takesWholeItems {
            await self.performClean(pending.parts, pending.folders, of: item)
        } else {
            await self.performClean(pending.items, mode: pending.mode)
        }
    }

    /// Whether these items need a yes first: everything does when deleting
    /// for good, and Simulators and Homebrew always, since their tools delete
    /// them. Parts of what Xcode builds into do while Xcode is open, which
    /// may have the project open, and a clean that takes a folder kept for its
    /// git repository, or one that doesn't count, always does.
    func needsConfirmation(_ items: [Item], parts: Set<ItemPart> = [], mode: CleanMode? = nil) -> Bool {
        self.resolved(mode) == .delete || items.contains(where: \.cleanedByItsTool)
            || (!parts.isEmpty && self.apps.running.contains(.xcode) && items.contains(where: \.xcodeBuildsInto))
            || items.contains { self.scan.rows[$0]?.cleanTakesKeptFolder(parts) ?? false }
            || items.contains { self.scan.rows[$0]?.uncountedFolders(among: parts).isEmpty == false }
    }

    /// - Parameter afterAlert: an alert is closing, so give it a moment
    ///   before showing the question.
    private func confirmOrClean(
        _ items: [Item],
        parts: Set<ItemPart> = [],
        folders: [CheckedFolder] = [],
        mode: CleanMode? = nil,
        afterAlert: Bool = false,
    ) {
        // With nothing it can take, there is no question: it says why they stay.
        if let item = items.first, parts.isEmpty, !folders.isEmpty, folders.allSatisfy(\.stays) {
            let lines = folders.filter { !$0.isGone }.map { $0.skipped(at: self.scan.tilde($0.folder.path)) }
            let gone = folders.filter(\.isGone).map(\.goneLine)
            self.show(.leftAlone([LeftAlone(item: item, lines: lines)], gone: gone))
        } else if !folders.isEmpty || self.needsConfirmation(items, parts: parts, mode: mode) {
            self.goOn {
                await self.ask(about: items) {
                    if afterAlert {
                        try? await Task.sleep(for: .milliseconds(300))
                    }
                    guard let item = items.first, !parts.isEmpty || !folders.isEmpty else {
                        return PendingClean(items: items, stage: .confirm, rows: self.scan.rows, mode: mode)
                    }

                    return await self.scan.partsQuestion(parts, folders, of: item, apps: self.apps, stage: .confirm)
                }
            }
        } else if let item = items.first, !parts.isEmpty {
            self.goOn {
                await self.performClean(parts, [], of: item)
            }
        } else {
            self.goOn {
                await self.performClean(items, mode: mode)
            }
        }
    }

    /// Asks what `makeQuestion` gives, which can take a moment, unless a scan
    /// took the rows of `items` meanwhile: it would name nothing.
    private func ask(about items: [Item], _ makeQuestion: () async -> PendingClean) async {
        let results = { items.map { self.scan.rows[$0]?.result } }
        let before = results()
        let question = await makeQuestion()
        guard !before.contains(nil), before == results() else {
            self.show(.rowsTaken)
            return
        }

        self.pendingClean = question
    }

    /// Asks or cleans in a task of its own, which counts as underway until it has.
    private func goOn(_ step: @escaping () async -> Void) {
        self.underway += 1
        Task {
            await step()
            self.underway -= 1
        }
    }
}

// MARK: Cleaning

extension CleaningModel {
    func performClean(_ items: [Item], mode: CleanMode? = nil) async {
        guard let cleaner = self.scan.beginCleaning() else {
            self.show(.rowsTaken)
            return
        }

        defer { self.run.ended() }
        self.unrecognized.cleanStarts()
        self.takenForPanel = mode == nil ? self.takenForPanel.subtracting(items) : self.takenForPanel.union(items)
        let mode = self.resolved(mode)
        var leftAlone: [LeftAlone] = []
        var gone: [String] = []

        // Xcode may have been opened since the question was asked.
        await self.apps.refresh()
        for (index, item) in items.enumerated() {
            guard self.run.starts(item, number: index + 1, of: items.count) else {
                break
            }
            guard let row = self.scan.rows[item], row.isLive, var result = row.result else {
                continue
            }

            if item.needsXcodeClosed, !self.apps.running.isEmpty {
                leftAlone.append(LeftAlone(item: item, lines: ["Skipped \(item.name): \(self.apps.sentence)"]))
                continue
            }
            self.earlier.cleaning(item)
            self.scan.startCleaning(item, kilobytes: nil, uncounted: 0)
            let outcome = await self.scan.countingDown(item) { await cleaner.clean(result, mode: mode, progress: $0) }
            // Or while this item went. Nothing waits from here to the next
            // item's start, so the window draws this end and that start once.
            await self.apps.refresh()
            leftAlone.append(LeftAlone(item: item, lines: outcome.warnings))
            // What something else removed since the scan is off the row, and doesn't count.
            if !outcome.gone.isEmpty {
                let ticked = self.marks.markedParts(of: item)
                self.marks.cleaned(ticked.filter { result.isGone($0, among: outcome.gone) }, of: item)
                result = result.removing(gone: outcome.gone)
                self.scan.finishCleaningParts(item, left: result, took: 0)
            }
            // Some folders went and others didn't, or didn't count: those stay
            // on the row, to clean later.
            if let some = PartsCleanOutcome(outcome, of: result) {
                self.finish(PartsClean(outcome: some, before: result), of: item)
                self.marks.cleaned(item)
                continue
            }
            // All of it was gone: nothing is left, which the notice says.
            if outcome.foundNothing {
                self.scan.finishCleaningParts(item, left: result.emptied, took: 0)
                self.marks.cleaned(item)
                self.marks.cleaned(self.marks.markedParts(of: item), of: item)
                gone.append("\(item.name): already gone, so there was nothing to clean.")
                continue
            }
            let removedSomething = !outcome.removed.isEmpty || outcome.toolSucceeded == true
            self.scan.finishCleaning(item, outcome: removedSomething ? outcome : nil)
            if removedSomething {
                withAnimation(Motion.animation(.easeInOut(duration: 0.4))) { self.marks.cleaned(item) }
                // What a parts clean put in the Trash can follow the rest back.
                self.partsCleans[item] = self.partsCleans[item].flatMap { $0.canPutBack ? $0 : nil }
                self.totals = self.totals.adding(result.kilobytes, inTrash: outcome.canPutBack)
            }
        }

        self.scan.endCleaning(warnings: leftAlone.flatMap(\.lines))
        self.show(.leftAlone(leftAlone, gone: gone))
    }

    private func performClean(_ parts: Set<ItemPart>, _ folders: [CheckedFolder], of item: Item) async {
        // Before anything waits, so no scan can change the row meanwhile.
        guard let cleaner = self.scan.beginCleaning() else {
            self.show(.rowsTaken)
            return
        }

        defer { self.run.ended() }
        self.unrecognized.cleanStarts()
        guard let row = self.scan.rows[item], row.state == .measured, row.hasPartsToClean || parts.isEmpty,
              let result = row.result, self.run.starts(item)
        else {
            self.scan.endCleaning(warnings: [])
            return
        }

        // Xcode may have been opened since the question was asked.
        if parts.contains(where: { $0.needsXcodeClosed(in: item) }) {
            await self.apps.refresh()
            if !self.apps.running.isEmpty {
                self.scan.endCleaning(warnings: [])
                self.show(.appsOpen(self.apps.running))
                return
            }
        }

        self.earlier.cleaning(item)
        var warnings: [String] = []
        var gone: [String] = []
        // Those with an Xcode archive go to the Trash also when the rest is
        // deleted, so on their own, to be put back.
        let trashed = self.resolved(nil) == .trash ? parts : parts.filter(result.holdsArchive)
        for (parts, mode) in [(parts.subtracting(trashed), CleanMode.delete), (trashed, .trash)] where !parts.isEmpty {
            let before = self.scan.rows[item]?.result ?? result
            let counted = before.countedKilobytes(of: parts)
            let all = parts.reduce(0) { $0 + before.kilobytes(of: $1) }
            self.scan.startCleaning(item, kilobytes: counted, uncounted: all - counted)
            let outcome = await self.scan.countingDown(item) {
                await cleaner.clean(parts, of: before, mode: mode, progress: $0)
            }
            let clean = PartsClean(outcome: outcome, before: before)
            self.finish(clean, of: item)
            warnings += outcome.outcome.warnings
            gone += clean.goneLines
        }
        // The question told of those already gone.
        let there = folders.filter { !$0.isGone }
        if !there.isEmpty {
            let left = await self.unrecognized.clean(there, of: item, with: cleaner)
            warnings += left.warnings
            gone += left.gone
        }
        self.scan.endCleaning(warnings: warnings)
        self.show(.leftAlone([LeftAlone(item: item, lines: warnings)], gone: gone))
    }

    /// Takes the parts that went off `item`'s row and counts them.
    private func finish(_ partsClean: PartsClean, of item: Item) {
        self.scan.finishCleaningParts(item, left: partsClean.left, took: partsClean.countedKilobytes)
        withAnimation(Motion.animation(.easeInOut(duration: 0.4))) {
            self.marks.cleaned(partsClean.listed.union(partsClean.outcome.gone.map(partsClean.before.listed)), of: item)
        }
        if !partsClean.parts.isEmpty {
            self.totals = self.totals.adding(partsClean.kilobytes, inTrash: partsClean.canPutBack)
            self.partsCleans[item] = partsClean.including(self.partsCleans[item])
        }
    }

    /// Shows `notice`, when it has something to say and the app isn't quitting.
    func show(_ notice: CleanNotice) {
        guard !notice.isEmpty, !self.run.isQuitting else {
            return
        }

        self.cleanNotice = notice
    }
}

// MARK: Put Back

extension CleaningModel {
    /// Moves what `clean` took of `item` before the last scan back where it
    /// was, and measures the item again: tools may have filled it since.
    func putBack(_ clean: EarlierClean, of item: Item) async {
        guard let putBack = await self.earlier.putBack(clean, of: item, setApart: { self.setApart(item) }) else {
            return
        }

        self.totals = self.totals.puttingBack(clean.kilobytes(of: putBack.restored))
        self.show(CleanNotice(putBack, tilde: self.scan.tilde))
    }

    /// Moves what cleaning `item` put in the Trash back where it was, for the
    /// caller to tell what couldn't come. It takes the rows as a clean does, so
    /// it waits for none and none for it.
    func bringBack(_ item: Item) async -> PutBackOutcome {
        guard let row = self.scan.rows[item], row.canPutBack, let outcome = row.outcome,
              let cleaner = self.scan.beginCleaning()
        else {
            return PutBackOutcome()
        }

        let result = await cleaner.putBack(outcome)
        self.earlier.tried([outcome], result)
        if !result.failed.isEmpty, !result.restored.isEmpty, let before = row.result {
            // Only some came back: they are on the row, and the rest can be tried again.
            let clean = PartsClean(outcome: PartsCleanOutcome(whole: outcome, of: before), before: before)
            let back = clean.restoring(result, into: clean.left)
            self.scan.finishCleaningParts(item, left: back, took: 0)
            self.totals = self.totals.puttingBack(back.kilobytes - clean.left.kilobytes)
            let earlier = self.partsCleans[item]
            self.partsCleans[item] = clean.left(after: result)?.including(earlier) ?? earlier
        } else if !result.restored.isEmpty {
            self.scan.putBack(item)
            self.totals = self.totals.puttingBack(row.kilobytes)
        }
        self.scan.endCleaning(warnings: [])
        return result
    }

    /// The same for what parts cleans of `item` put in the Trash since the scan.
    func bringPartsBack(of item: Item) async -> PutBackOutcome {
        guard let partsClean = self.toldPartsClean(of: item), partsClean.canPutBack, let row = self.scan.rows[item],
              var result = row.result, let cleaner = self.scan.beginCleaning()
        else {
            return PutBackOutcome()
        }

        let putBack = await cleaner.putBack(partsClean.outcome.outcome)
        self.earlier.tried([partsClean.outcome.outcome], putBack)
        // The rest was deleted for good: what came back is all there is.
        let restWasDeleted = row.state == .cleaned
        if restWasDeleted {
            result = result.emptied
        }
        let whole = partsClean.restoring(putBack, into: result)
        if !restWasDeleted {
            self.scan.putBackParts(item, whole: whole)
        } else if !putBack.restored.isEmpty {
            self.scan.finishCleaningParts(item, left: whole, took: 0)
        }
        self.totals = self.totals.puttingBack(partsClean.kilobytes(backWith: putBack))
        // What couldn't come back can be tried again.
        self.partsCleans[item] = partsClean.left(after: putBack)
        self.scan.endCleaning(warnings: [])
        return putBack
    }
}

// MARK: Folders Xcode didn't make

extension CleaningModel {
    /// Whether the window has nothing else to ask or say, and nothing is
    /// being cleaned.
    var canAsk: Bool {
        self.pendingClean == nil && self.cleanNotice == nil && self.underway == 0 && !self.isCleaning
    }

    /// Waits until the window can ask, with which apps are open looked up
    /// right before.
    private func waitToAsk() async {
        repeat {
            if !self.canAsk {
                for await _ in Observations.untilFinished({ self.canAsk ? .finish : .next(()) }) {}
                // The alert that was open may still be closing.
                try? await Task.sleep(for: .milliseconds(300))
            }
            await self.apps.refresh()
        } while !self.canAsk && !Task.isCancelled
    }
}
