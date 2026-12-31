import Darwin
import Dispatch
import Foundation
import Synchronization
public import System

public enum CleanMode: Sendable, Equatable {
    /// Move to the Trash, so each folder can be put back.
    case trash
    /// Delete for good, like `rm -rf`.
    case delete
}

/// What cleaning one item did.
public struct CleanOutcome: Sendable {
    public struct Removed: Sendable, Hashable {
        /// The resolved path the folder had.
        public var original: String
        /// Where it is now, for `.trash`; nil when it was deleted.
        public var trashed: String?
        /// Which folder that is, as another can take its path once the
        /// Trash is emptied; nil when it couldn't be read, and then it is
        /// never put back.
        var trashedID: FileID?
        /// When it went, as a Put Back can take from several cleans at once.
        var date: Date?
        /// What it took, nil when unknown.
        var kilobytes: Int64?
        /// Whether it may have taken more than that: the scan couldn't read
        /// it all, or nobody knows.
        var atLeast = true
    }

    public var item: Item
    public var mode: CleanMode
    public var removed: [Removed] = []
    /// Paths something else removed since the scan.
    public var gone: [String] = []
    /// Paths left alone because they, or what git says of them, changed
    /// since the scan.
    public var skipped: [String] = []
    /// Paths that could not be fully removed.
    public var failed: [String] = []
    /// Those of `failed` and `skipped` that a try deleted some of. Nobody can
    /// tell how much, and the scan's size isn't theirs any more.
    public internal(set) var stopped: Set<String> = []
    /// Why each of `failed` couldn't go, when the system said: the errno of
    /// the step that failed.
    public var reasons: [String: Errno] = [:]
    /// For simulators and Homebrew: whether simctl or brew reported success.
    public var toolSucceeded: Bool?
    /// The bash script's warnings, without the "<command>: " prefix.
    public var warnings: [String] = []
    /// DerivedData, when only parts of it went: cleaning the rest takes it
    /// too, and Put Back then makes it again.
    var partsFolder: String?
    /// The folders each part went through, when cleaning the whole of
    /// DerivedData left one of them.
    var parts: [ItemPart: [String]]?

    /// What one try at one of the item's paths did.
    enum Attempt: Equatable {
        /// Already gone, e.g. inside a folder deleted earlier in this run.
        case gone
        /// Changed since the scan, so left alone.
        case skipped
        /// A folder there is now a reason to keep, as the warning says.
        case kept(warning: String)
        case removed(Removed)
        case failed(Errno?)

        var failed: Bool {
            if case .failed = self {
                return true
            }
            return false
        }
    }

    /// Whether everything removed can be put back.
    public var canPutBack: Bool {
        self.mode == .trash && !self.removed.isEmpty && self.removed.allSatisfy { $0.trashed != nil }
    }

    /// Whether every folder was gone before the clean, so it had nothing to do.
    public var foundNothing: Bool {
        self.toolSucceeded == nil && self.removed.isEmpty && self.skipped.isEmpty && self.failed.isEmpty
    }

    /// Adds what `attempt` did with `path`, with the bash script's warning
    /// when it left the path alone. With `saysWhy`, a failed path's warning
    /// ends with why it couldn't go, when the system said.
    mutating func record(_ attempt: Attempt, of path: String, policy: PathPolicy, saysWhy: Bool) {
        switch attempt {
        case .gone:
            self.gone.append(path)
        case .skipped:
            self.skipped.append(path)
            self.warnings.append(
                "Skipped \(policy.tilde(path)): it changed since the scan and may now lead outside your home folder.",
            )
        case let .kept(warning):
            self.skipped.append(path)
            self.warnings.append(warning)
        case let .removed(removed):
            self.removed.append(removed)
        case let .failed(reason):
            self.failed.append(path)
            self.reasons[path] = reason
            let warning = self.mode == .delete
                ? "Couldn't fully delete \(policy.tilde(path))"
                : "Couldn't move \(policy.tilde(path)) to the Trash"
            if saysWhy, let reason {
                self.warnings.append("\(warning): \(reason.explanation)")
            } else {
                self.warnings.append(warning)
            }
        }
    }
}

extension Engine {
    /// Cleans one scanned item. Every path is checked again with the policy
    /// right before it goes; one that no longer resolves to the same place is
    /// skipped with a warning. So is a build folder that git tracks since the
    /// scan, or that got a git repository or an Xcode archive since, any folder
    /// with another disk mounted in it, and one of DerivedData's or a cache
    /// with a git worktree's commits nobody was told of. With
    /// `retriesFailedRemovals`, each path that couldn't go is tried once more
    /// after the others; the warnings stay in the paths' order. Simulators go
    /// through `simctl delete unavailable` and Homebrew through `brew
    /// cleanup` whatever the mode, since those tools own their files.
    ///
    /// - Parameter progress: while deleting, what is gone so far across the
    ///   item's paths, several times a second, from any thread.
    public func clean(
        _ result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (DeleteProgress) -> Void)? = nil,
    ) async -> CleanOutcome {
        if let outcome = await self.cleanAroundKept(result, mode: mode, progress: progress) {
            return outcome
        }

        return await self.clean(result, others: OtherFolders(), mode: mode, progress: progress)
    }

    /// The same, where `others` are the paths cleaned as DerivedData's other
    /// folders, each looked at again right before it goes. Without
    /// `triesAgain`, a path that couldn't go isn't tried once more, for a
    /// caller whose own checks came before the first try.
    func clean(
        _ result: ItemResult,
        others: OtherFolders,
        triesAgain: Bool = true,
        mode: CleanMode,
        progress: (@Sendable (DeleteProgress) -> Void)?,
    ) async -> CleanOutcome {
        let interval = signposts.clean(result.item, mode: mode)
        defer {
            interval.end()
        }

        var outcome = CleanOutcome(item: result.item, mode: mode)
        let tally = Tally(progress)
        switch result.item {
        case .simulators:
            let succeeded = await tools.simctl.deleteUnavailable()
            outcome.toolSucceeded = succeeded
            if !succeeded {
                outcome.warnings.append("Couldn't delete unavailable simulators.")
            }
        case .homebrew:
            let succeeded = await tools.brew.cleanup()
            outcome.toolSucceeded = succeeded
            if !succeeded {
                outcome.warnings.append("brew cleanup failed. Run it yourself to see why.")
            }
        default:
            var attempts: [CleanOutcome.Attempt] = []
            for path in result.paths {
                let attempt = await self.attempt(path, of: result, others: others, mode: mode, tally: tally)
                if case let .failed(reason) = attempt {
                    CleanLog().failed(path, of: result.item, mode: mode, reason: reason, try: 1)
                }
                attempts.append(attempt)
            }
            if triesAgain, config.retriesFailedRemovals {
                await self.retry(&attempts, of: result, others: others, mode: mode, tally: tally)
            }
            for (path, attempt) in zip(result.paths, attempts) {
                outcome.record(attempt, of: path, policy: policy, saysWhy: config.explainsFailedRemovals)
            }
        }
        return outcome.weighed(
            against: result,
            deleted: tally.deleted,
            uncounted: tally.uncounted,
            at: dependencies.clock.now(),
        )
    }

    /// Tries each path that failed once more, after the item's others: what
    /// held one up, like a folder something was still writing to, has often
    /// passed by then. One in a worktree isn't: the first try did change it,
    /// so it is recent now, and what held it up may be a build.
    private func retry(
        _ attempts: inout [CleanOutcome.Attempt],
        of result: ItemResult,
        others: OtherFolders,
        mode: CleanMode,
        tally: Tally,
    ) async {
        for (index, path) in result.paths.enumerated()
            where attempts[index].failed && result.worktrees?[path] == nil
        {
            var attempt = await self.attempt(path, of: result, others: others, mode: mode, tally: tally)
            // Deleting, a path gone now went with the first try's rest.
            if attempt == .gone, mode == .delete {
                attempt = .removed(.init(original: path, trashed: nil))
            }
            switch attempt {
            case let .failed(reason):
                CleanLog().failed(path, of: result.item, mode: mode, reason: reason, try: 2)
            case .removed:
                CleanLog().recovered(path, of: result.item, mode: mode)
            case .gone,
                 .kept,
                 .skipped:
                break
            }
            attempts[index] = attempt
        }
    }

    /// One try at `path`, checked again with the policy and git first.
    private func attempt(
        _ path: String,
        of result: ItemResult,
        others: OtherFolders,
        mode: CleanMode,
        tally: Tally,
    ) async -> CleanOutcome.Attempt {
        // Which one the checks below are of: another can take its path meanwhile.
        guard let approved = FileID(path) else {
            // The script takes one it can't look at for gone, and says nothing.
            guard config.explainsFailedRemovals, let reason = FileSystem.lookupFailure(path) else {
                return .gone
            }

            return .failed(reason)
        }

        // The list holds resolved paths, so any change since the scan
        // (like a folder swapped for a symlink) makes this check fail.
        guard policy.stillSafe(path) else {
            return .skipped
        }

        if let warning = others.reasonToKeep(path, id: approved, files: dependencies.files, policy: policy) {
            return .kept(warning: warning)
        }

        if let warning = await self.reasonToKeep(path, of: result, started: tally.deleted[path] != nil) {
            return .kept(warning: warning)
        }

        // Last, as close as it gets to the folder going.
        if config.keepsFoldersWithDisks, let warning = self.disks.reasonToKeep(path, policy: policy) {
            return .kept(warning: warning)
        }

        do {
            switch mode {
            case .delete:
                let counted = result.uncountedFolder(path) == nil
                defer {
                    tally.finish(path, counted: counted)
                }
                try await Self.offPool { [files = dependencies.files] in
                    try files.remove(path) { tally.report($0, of: path, counted: counted) }
                }
                return .removed(.init(original: path, trashed: nil))
            case .trash:
                return try self.trash(path, approved: approved)
            }
        } catch {
            return .failed(Errno(error))
        }
    }

    /// Why git or an Xcode archive keeps a folder the scan listed, nil when it
    /// can go or its item has nothing to ask. One this clean has `started` to
    /// delete isn't asked whether it is still a build folder: what shows that
    /// Xcode wrote one is inside it, and may have gone first.
    func reasonToKeep(_ path: String, of result: ItemResult, started: Bool = false) async -> String? {
        guard config.keepsFoldersWithRepositories,
              let scanner = Scanners.scanner(for: result.item) as? any KeepingScanner
        else {
            return nil
        }

        // First, as it says when it couldn't read the folder: then what shows
        // that Xcode wrote one only looks gone.
        if let warning = await scanner.reasonToKeep(
            path,
            of: result,
            config: config,
            dependencies: dependencies,
            policy: policy,
        ) {
            return warning
        }

        return started ? nil : scanner.reasonItChanged(path, policy: policy)
    }

    /// Runs `work` on a GCD thread, so a delete that takes a minute doesn't
    /// hold one of the few threads Swift concurrency runs tasks on.
    private static func offPool(_ work: @escaping @Sendable () throws -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result { try work() })
            }
        }
    }

    /// Moves what a Trash clean removed back where it was. A folder is put
    /// back only when nothing has taken its place, here or in the Trash, and
    /// its parent still resolves to the same folder, one `isIntact(_:)` allows,
    /// or is the DerivedData its item was, gone since.
    public func putBack(_ outcome: CleanOutcome) async -> PutBackOutcome {
        outcome.removed.reduce(PutBackOutcome()) { result, removed in
            result.adding(self.putBack(removed, partsFolder: outcome.partsFolder))
        }
    }

    /// Moves one folder back, by the same rules; `partsFolder` is the
    /// DerivedData to make again when it is gone.
    func putBack(_ removed: CleanOutcome.Removed, partsFolder: String? = nil) -> PutBackOutcome {
        guard let trashed = removed.trashed else {
            return PutBackOutcome()
        }

        let parent = FileSystem.dirname(removed.original)
        if self.leftTheTrash(trashed) {
            return PutBackOutcome(failed: [removed.original], missing: [removed.original])
        }
        // First, as another folder can have its name in the Trash by now.
        guard let known = removed.trashedID, FileID(trashed) == known else {
            return PutBackOutcome(failed: [removed.original])
        }

        if FileSystem.existsOrIsSymlink(removed.original) {
            return PutBackOutcome(failed: [removed.original], replaced: [removed.original])
        }

        let remade = self.isIntact(parent) ? nil : self.makeAgain(parent, as: partsFolder)
        guard self.isIntact(parent) else {
            remade?.removeIfEmpty()
            return PutBackOutcome(failed: [removed.original])
        }

        let moved = self.moveBack(trashed, to: removed.original, known: known)
        if moved.restored.isEmpty {
            // Only the folder made for it just now, not one that was there.
            remade?.removeIfEmpty()
        }
        return moved
    }

    /// Whether `trashed` is surely gone from the Trash, as once it is emptied.
    /// One that can't be looked at, or whose disk isn't there, may come back.
    private func leftTheTrash(_ trashed: String) -> Bool {
        !FileSystem.existsOrIsSymlink(trashed) && FileSystem.lookupFailure(trashed) == nil
            && FileSystem.physicalDirectory(FileSystem.dirname(trashed)) != nil
    }

    /// Moves `trashed` back, which counts only when it is the `known` folder
    /// that came. The move goes by name, so another one can take that name in
    /// the Trash right before it: that one stays at `original`, since another
    /// move would go by name too, and could take what nobody checked.
    private func moveBack(_ trashed: String, to original: String, known: FileID) -> PutBackOutcome {
        // The move refuses links, and the Trash may always have been behind one.
        let trash = FileSystem.dirname(trashed)
        let source = "\(FileSystem.physicalDirectory(trash) ?? trash)/\(FileSystem.basename(trashed))"
        guard (try? tools.trash.putBack(source, to: original)) != nil, let landed = FileID(original) else {
            return PutBackOutcome(failed: [original])
        }
        guard known.isAnother(than: landed, keepsIDs: FileSystem.keepsFileIDs(original)) else {
            return PutBackOutcome(restored: [original])
        }

        return PutBackOutcome(failed: [original], strays: [original])
    }

    /// Whether `folder` still resolves to itself, and is one things go to the
    /// Trash from: home, an applications folder, or a folder in either.
    private func isIntact(_ folder: String) -> Bool {
        guard let real = FileSystem.physicalDirectory(folder), real.bytesEqual(folder) else {
            return false
        }

        return policy.isInsideOrHome(real) || self.largeThingsPlaces.root(of: "\(real)/") != nil
    }

    /// Makes the DerivedData a clean's parts were in again, empty, and no
    /// other folder.
    private func makeAgain(_ folder: String, as partsFolder: String?) -> RemadeFolder? {
        guard partsFolder?.bytesEqual(folder) == true, self.isIntact(FileSystem.dirname(folder)) else {
            return nil
        }

        return RemadeFolder(folder)
    }
}

/// Adds up the bytes each deleted path reports into one running total, and
/// keeps each path's own.
private final class Tally: Sendable {
    private let progress: (@Sendable (DeleteProgress) -> Void)?
    /// `current` is nil until something of the path went.
    private let bytes = Mutex((finished: DeleteProgress(), current: Int64?.none, byPath: [String: Int64]()))
    private let more = Mutex<Set<String>>([])

    init(_ progress: (@Sendable (DeleteProgress) -> Void)?) {
        self.progress = progress
    }

    /// The bytes that went of each path, over all its tries: 0 when what went
    /// has another name elsewhere, and none for a path nothing went of.
    var deleted: [String: Int64] {
        self.bytes.withLock { $0.byPath }
    }

    /// Those of `deleted` that more went of than its bytes say.
    var uncounted: Set<String> {
        self.more.withLock(\.self)
    }

    /// `current` is nil when some of `path` went that nobody counted.
    func report(_ current: Int64?, of path: String, counted: Bool) {
        if current == nil {
            self.more.withLock { _ = $0.insert(path) }
        }
        // Threads report out of order now and then; the total only grows,
        // and goes out under the lock so it arrives in order too.
        self.bytes.withLock {
            let most = max($0.current ?? 0, current ?? 0)
            $0.current = most
            self.progress?($0.finished.adding(most, counted: counted))
        }
    }

    func finish(_ path: String, counted: Bool) {
        self.bytes.withLock {
            guard let current = $0.current else {
                return
            }

            $0.byPath[path, default: 0] += current
            $0.finished = $0.finished.adding(current, counted: counted)
            $0.current = nil
        }
    }
}
