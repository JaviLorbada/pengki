import PengkiKit

/// The kit's `Engine` as `ScanModel` hands it to a clean: it cleans and puts
/// back, then has what went or came back written down. Only a quit waits for
/// the writing, so a record that is slow, or can't be written, holds up no
/// clean and fails none.
///
/// One serves all the cleans of a scan. The rows keep the scan's sizes, so it
/// remembers the folders a delete stopped halfway in, and gives them no amount
/// until their item is measured again.
actor RecordingCleaner: Cleaner {
    private let cleaner: any Cleaner
    private let writer: RecordWriter
    private let clock: any WallClock
    /// The folders a delete stopped halfway in, each with the items measured
    /// again since: a folder can be in several items.
    private var stopped: [String: Set<Item>] = [:]

    init(cleaner: any Cleaner, writer: RecordWriter, clock: any WallClock) {
        self.cleaner = cleaner
        self.writer = writer
        self.clock = clock
    }

    func clean(
        _ result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (DeleteProgress) -> Void)?,
    ) async -> CleanOutcome {
        let outcome = await self.cleaner.clean(result, mode: mode, progress: progress)
        return await self.add(outcome, of: result)
    }

    func clean(
        _ parts: Set<ItemPart>,
        of result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (DeleteProgress) -> Void)?,
    ) async -> PartsCleanOutcome {
        var outcome = await self.cleaner.clean(parts, of: result, mode: mode, progress: progress)
        outcome.outcome = await self.add(outcome.outcome, of: result)
        return outcome
    }

    func clean(_ folder: UnrecognizedFolder, of result: ItemResult, told: FolderCheck) async -> CleanOutcome {
        let outcome = await self.cleaner.clean(folder, of: result, told: told)
        return await self.add(outcome, of: result)
    }

    func putBack(_ outcome: CleanOutcome) async -> PutBackOutcome {
        let putBack = await self.cleaner.putBack(outcome)
        await self.add(outcome.lines(for: putBack, by: .app, at: self.clock.now()))
        return putBack
    }

    /// The sizes in `item`'s row are new: they no longer hold what a stopped
    /// delete took.
    func measuredAgain(_ item: Item) {
        self.stopped = self.stopped.mapValues { $0.union([item]) }
    }

    /// Writes down `outcome`, and returns it as written, for its Put Back.
    private func add(_ outcome: CleanOutcome, of result: ItemResult) async -> CleanOutcome {
        let unsure = self.stopped.filter { !$0.value.contains(result.item) }
        let sure = outcome.withoutSizes(of: Set(unsure.keys))
        for folder in outcome.stopped {
            self.stopped[folder] = []
        }
        await self.add([sure.line(of: result, by: .app, at: self.clock.now())].compactMap(\.self))
        return sure
    }

    /// Before the clean says it has ended, so a quit right after it finds the
    /// lines being written.
    private func add(_ lines: [CleanedLine]) async {
        if !lines.isEmpty {
            await self.writer.write(lines)
        }
    }
}
