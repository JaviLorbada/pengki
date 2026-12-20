import PengkiKit

/// Times a scan from its start: until every item was measured, and until
/// the listings it waits for, the extras, worktrees, Android Studio's and
/// the coding agents', were in too.
struct ScanStopwatch {
    /// What a scan waits for before it's done.
    enum Phase {
        /// Every item measured.
        case items
        /// The Xcodes, runtimes and simulators listed.
        case extras
        /// The worktrees listed, once the project folders are walked.
        case worktrees
        /// What Android Studio keeps, listed.
        case android
        /// What coding agents and AI tools keep, listed.
        case agents
    }

    private let start: ContinuousClock.Instant
    /// The listings the scan makes, which it waits for.
    private let listings: Set<Phase>
    /// Seconds from the start to each phase that is in.
    private let laps: [Phase: Double]

    /// Starts timing a scan made with `config`; it waits for the listings
    /// the config asks for.
    init(listing config: ScanConfig, start: ContinuousClock.Instant = .now) {
        let asked: [Phase: Bool] = [
            .extras: config.includeExtras,
            .worktrees: config.includeExtras && config.includeWorktrees,
            .android: config.includeAndroid,
            .agents: config.includeAgents,
        ]
        self.init(start: start, listings: Set(asked.filter(\.value).keys), laps: [:])
    }

    private init(start: ContinuousClock.Instant, listings: Set<Phase>, laps: [Phase: Double]) {
        self.start = start
        self.listings = listings
        self.laps = laps
    }

    /// The stopwatch with `phase` in at `now`.
    func lap(_ phase: Phase, at now: ContinuousClock.Instant = .now) -> ScanStopwatch {
        ScanStopwatch(
            start: self.start,
            listings: self.listings,
            laps: self.laps.merging([phase: (now - self.start) / .seconds(1)]) { $1 },
        )
    }

    /// Seconds from the start until every item was measured, and until
    /// everything was in; nil until then.
    var timing: (items: Double, total: Double)? {
        guard let items = self.laps[.items], self.listings.allSatisfy({ self.laps[$0] != nil }) else {
            return nil
        }

        return (items, self.laps.values.max() ?? items)
    }
}
