import os
import PengkiKit

/// The kit's `Engine` as `ScanModel` hands it to a clean: it cleans and puts
/// back, then writes down what went or came back. No one waits for the
/// writing, so a record that is slow, or can't be written, holds up no clean
/// and fails none.
///
/// One serves all the cleans of a scan. The rows keep the scan's sizes, so it
/// remembers the folders a delete stopped halfway in, and gives them no amount
/// until their item is measured again.
actor RecordingCleaner: Cleaner {
    private let cleaner: any Cleaner
    private let record: any CleanedRecording
    private let clock: any WallClock
    /// The folders a delete stopped halfway in, each with the items measured
    /// again since: a folder can be in several items.
    private var stopped: [String: Set<Item>] = [:]

    init(cleaner: any Cleaner, record: any CleanedRecording, clock: any WallClock) {
        self.cleaner = cleaner
        self.record = record
        self.clock = clock
    }

    func clean(
        _ result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (DeleteProgress) -> Void)?,
    ) async -> CleanOutcome {
        let outcome = await self.cleaner.clean(result, mode: mode, progress: progress)
        return self.add(outcome, of: result)
    }

    func clean(
        _ parts: Set<ItemPart>,
        of result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (DeleteProgress) -> Void)?,
    ) async -> PartsCleanOutcome {
        var outcome = await self.cleaner.clean(parts, of: result, mode: mode, progress: progress)
        outcome.outcome = self.add(outcome.outcome, of: result)
        return outcome
    }

    func clean(_ folder: UnrecognizedFolder, of result: ItemResult, told: FolderCheck) async -> CleanOutcome {
        let outcome = await self.cleaner.clean(folder, of: result, told: told)
        return self.add(outcome, of: result)
    }

    func putBack(_ outcome: CleanOutcome) async -> PutBackOutcome {
        let putBack = await self.cleaner.putBack(outcome)
        self.add(outcome.lines(for: putBack, by: .app, at: self.clock.now()))
        return putBack
    }

    /// The sizes in `item`'s row are new: they no longer hold what a stopped
    /// delete took.
    func measuredAgain(_ item: Item) {
        self.stopped = self.stopped.mapValues { $0.union([item]) }
    }

    /// Writes down `outcome`, and returns it as written, for its Put Back.
    private func add(_ outcome: CleanOutcome, of result: ItemResult) -> CleanOutcome {
        let unsure = self.stopped.filter { !$0.value.contains(result.item) }
        let sure = outcome.withoutSizes(of: Set(unsure.keys))
        for folder in outcome.stopped {
            self.stopped[folder] = []
        }
        self.add([sure.line(of: result, by: .app, at: self.clock.now())].compactMap(\.self))
        return sure
    }

    private func add(_ lines: [CleanedLine]) {
        guard !lines.isEmpty else {
            return
        }

        Task { [record] in
            do {
                try await record.add(lines)
            } catch {
                Logger(subsystem: ProductInfo.bundleIdentifier, category: "Clean")
                    .error("Couldn't write down what was cleaned: \(String(describing: error))")
            }
        }
    }
}
