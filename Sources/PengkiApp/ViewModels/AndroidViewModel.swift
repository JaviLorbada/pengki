import Foundation
import Observation
import PengkiKit

/// The three Android screens' own state: Android Studio, the SDK and its
/// emulators, and Gradle's caches. Each keeps its own selection, and
/// reveals an entry in Finder. Gradle's folders go to the Trash and back.
@MainActor
@Observable
final class AndroidViewModel {
    /// The entry selected on each screen, by path.
    private(set) var selectedPaths: [Screen: String] = [:]
    let removal = Removal<TrashQuestion>()
    /// The folders moved to the Trash since the app opened, the last first.
    private(set) var trashed: [TrashedEntry] = []
    /// Why the last one stayed, or didn't come back.
    private(set) var problem: String?
    private let window: any Navigation
    private let scan: any Listings
    private let preferences: Preferences
    private let finder: any FileRevealing

    init(window: any Navigation, scan: any Listings, preferences: Preferences, finder: any FileRevealing) {
        self.window = window
        self.scan = scan
        self.preferences = preferences
        self.finder = finder
    }

    /// Days unused before an emulator or system image is flagged.
    var staleDays: Int {
        self.preferences.staleDays
    }

    /// What the Android screen showing lists, in the order it shows them.
    var entries: [AndroidEntry] {
        guard let android = self.scan.android else {
            return []
        }

        switch self.window.screen {
        case .androidStudios:
            return android.studios
        case .androidSDK:
            return android.emulators + android.systemImages + android.platforms + android.buildTools
                + android.otherSDKParts
        case .gradleCaches:
            return android.gradleCaches
        default:
            return []
        }
    }

    /// The entry selected on this screen, or the first flagged one, or the first.
    var current: AndroidEntry? {
        let entries = self.entries
        return entries.first { $0.path == self.chosen }
            ?? entries.first { $0.flagReason(staleDays: self.staleDays) != nil }
            ?? entries.first
    }

    /// The path chosen on this screen, if any.
    var chosen: String? {
        self.selectedPaths[self.window.screen]
    }

    /// Selects `entry` on the screen showing.
    func select(_ entry: AndroidEntry) {
        self.selectedPaths[self.window.screen] = entry.path
    }

    /// A row's and the inspector's Reveal in Finder.
    func reveal(_ entry: AndroidEntry) {
        self.finder.reveal(entry.path)
    }

    /// Why nothing can be moved to the Trash or put back right now, or nil
    /// when it can.
    var removalBlock: LocalizedStringResource? {
        self.scan.removalBlock
    }

    /// Selects a folder of Gradle's and asks before it goes. An answer about
    /// what runs that comes once another entry is selected asks nothing.
    func askToRemove(_ entry: AndroidEntry) async {
        guard self.removalBlock == nil, entry.kind == .gradleCache else {
            return
        }

        self.select(entry)
        self.problem = nil
        let use = await AndroidUse.gradle(self.scan.gradleUse())
        guard self.current?.path == entry.path, !self.removal.isRemoving else {
            return
        }

        self.removal.ask(TrashQuestion(entry: entry, use: use))
    }

    /// Moves the folder asked about to the Trash, and closes the sheet. When
    /// something started that the question didn't say, it asks again instead.
    func remove(_ asked: TrashQuestion) async {
        var again: TrashQuestion?
        await self.removal.run(asked, failure: "") { asked in
            let now = await AndroidUse.gradle(self.scan.gradleUse())
            guard asked.use.covers(now) else {
                again = TrashQuestion(entry: asked.entry, use: now, isAgain: true)
                return true
            }

            switch await self.scan.moveToTrash(asked.entry) {
            case let .moved(removed):
                self.trashed.insert(TrashedEntry(entry: asked.entry, removed: removed), at: 0)
            case .gone:
                self.problem = "\(asked.entry.title) was already gone."
            case let .stayed(warning, _):
                self.problem = warning
            }
            return true
        }
        if let again {
            self.removal.ask(again)
        }
    }

    /// "Moved Gradle's caches folder to the Trash, 9 GB."; nil when none went.
    var trashedText: String? {
        guard let last = self.trashed.first else {
            return nil
        }

        let what = self.trashed.count == 1 ? last.entry.trashName : "\(self.trashed.count) of Gradle's folders"
        let size = SizeText.of(kilobytes: self.trashed.reduce(0) { $0 + $1.entry.kilobytes })
        return "Moved \(what) to the Trash, \(size)."
    }

    /// Puts back every folder moved to the Trash since the app opened. One
    /// that stays there can be tried again.
    func putBack() async {
        let asked = self.trashed
        guard let outcomes = await self.scan.putBack(asked) else {
            self.problem = "Nothing was put back: \(ProductInfo.name) was busy. Try again."
            return
        }

        self.trashed = zip(asked, outcomes).filter { $1.restored.isEmpty && $1.missing.isEmpty }.map(\.0)
        let notice = CleanNotice(outcomes.reduce(PutBackOutcome()) { $0.adding($1) }) { path in
            self.scan.policy?.tilde(path) ?? path
        }
        self.problem = notice.isEmpty ? nil : notice.message
    }

    /// Selects the entry above or below the one shown, as an arrow key does,
    /// from one card into the next, and gives its path, for the list to
    /// scroll to.
    func select(_ move: RowMove) -> String? {
        guard let entry = move.row(in: self.entries, from: self.current?.id) else {
            return nil
        }

        self.select(entry)
        return entry.id
    }

    /// What the screen showing says under its title.
    var subtitle: String {
        let android = self.scan.android
        let isLoading = self.scan.isLoadingAndroid
        return switch self.window.screen {
        case .androidStudios:
            StatusText.androidStudios(android, isLoading: isLoading)
        case .androidSDK:
            StatusText.androidSDK(android, isLoading: isLoading)
        case .gradleCaches:
            StatusText.gradleCaches(android, isLoading: isLoading)
        default:
            ""
        }
    }
}
