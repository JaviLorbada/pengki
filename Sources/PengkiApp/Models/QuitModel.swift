import Observation

/// Every way to quit asks here first. With nothing running the app goes at
/// once. A scan is stopped. A clean is asked about, unless macOS is logging
/// out, restarting or shutting down: then no other item starts, and the app
/// goes after two seconds at most, so the Mac never waits on it. What a clean
/// took is written down first, within two seconds too.
@MainActor
final class QuitModel {
    enum Reply {
        case now
        /// Held back, and it goes ahead by itself.
        case later
        /// The app stays open: the question, or the clean, comes first.
        case stay
    }

    /// The quit held back, until it goes ahead. There is only ever one.
    private(set) var held: Task<Void, Never>?
    /// The question, and once it was answered with finishing, the wait for
    /// the item to end.
    private(set) var question: Task<Void, Never>?
    private var isAsking = false
    private var quitsNow = false
    private let scan: any ScanStopping
    private let cleaning: any CleanStopping
    private let record: any RecordWriting
    private let asker: any QuitAsking
    private let app: any AppActivating

    init(
        scan: any ScanStopping,
        cleaning: any CleanStopping,
        record: any RecordWriting,
        asker: any QuitAsking,
        app: any AppActivating,
    ) {
        self.scan = scan
        self.cleaning = cleaning
        self.record = record
        self.asker = asker
        self.app = app
    }

    /// Whether the app can go. Asked again while it waits or asks, it still
    /// does, once.
    /// - Parameter bySystem: macOS is logging out, restarting or shutting
    ///   down, and waits for the app.
    func requested(bySystem: Bool) -> Reply {
        if self.held != nil {
            return .later
        }
        // Before the scan: a clean can run while a scan's listings still load.
        guard self.cleaning.isCleaning, !self.quitsNow else {
            self.quitsNow = false
            guard self.scan.isScanTaskRunning || self.record.isWritingRecord else {
                return .now
            }

            self.hold { quit in
                await quit.scanStopped()
                await quit.recordWritten()
            }
            return .later
        }

        // A Put Back takes a moment, and has nothing to choose.
        guard !bySystem, let progress = self.cleaning.progress else {
            self.question?.cancel()
            self.asker.takeBack()
            self.cleaning.stopAfterItem()
            self.hold { quit in
                await quit.scanStopped()
                await quit.cleanEnded()
                await quit.recordWritten()
            }
            return .later
        }

        if !self.isAsking {
            self.ask(progress)
        }
        return .stay
    }

    /// Asks, with how far the clean is kept up to date. Asked again after
    /// choosing to finish, the new answer counts. A clean that ends
    /// meanwhile leaves nothing to ask, and the app quits.
    private func ask(_ progress: CleanProgress) {
        self.question?.cancel()
        self.isAsking = true
        self.cleaning.quitAsked()
        self.question = Task {
            // A logout can come before this starts, with no question to take back yet.
            guard !Task.isCancelled else {
                self.isAsking = false
                return
            }

            let updates = Task {
                for await progress in Observations({ self.cleaning.progress }) {
                    if let progress {
                        self.asker.update(QuitPrompt(progress))
                    } else {
                        self.asker.takeBack()
                    }
                }
            }
            let answer = await self.asker.ask(QuitPrompt(progress))
            updates.cancel()
            self.isAsking = false
            guard !Task.isCancelled else {
                return
            }

            switch answer {
            case .cancel:
                self.cleaning.quitCancelled()
                return
            case .quitNow:
                // It doesn't wait for the item, but the app may still wait
                // for a scan to stop, and no other item starts meanwhile.
                self.cleaning.stopAfterItem()
                self.quitsNow = true
            case .finishItem:
                self.cleaning.stopAfterItem()
                await self.cleanEnded()
            case nil:
                await self.cleanEnded()
            }
            if !Task.isCancelled {
                self.app.terminate()
            }
        }
    }

    private func scanStopped() async {
        if self.scan.isScanTaskRunning {
            await self.scan.stopForQuit()
        }
    }

    private func recordWritten() async {
        for await _ in Observations.untilFinished({ self.record.isWritingRecord ? .next(()) : .finish }) {}
    }

    private func cleanEnded() async {
        for await _ in Observations.untilFinished({ self.cleaning.isCleaning ? .next(()) : .finish }) {}
    }

    /// Lets the quit go ahead once `work` ends or after two seconds,
    /// whichever comes first. The other is cancelled, so quitting never hangs.
    private func hold(_ work: @escaping @MainActor @Sendable (QuitModel) async -> Void) {
        self.held = Task {
            await withTaskGroup { group in
                group.addTask {
                    await work(self)
                }
                group.addTask {
                    try? await Task.sleep(for: .seconds(2))
                }
                await group.next()
                group.cancelAll()
            }
            self.app.resumeQuit()
        }
    }
}
