import Foundation
import Observation
import PengkiKit

/// The three Android screens' own state: Android Studio, the SDK and its
/// emulators, and Gradle's caches. Each keeps its own selection, and
/// reveals an entry in Finder. Emulators and Gradle's folders go to the Trash
/// and back.
@MainActor
@Observable
final class AndroidViewModel {
    /// The entry selected on each screen, by path.
    private(set) var selectedPaths: [Screen: String] = [:]
    let removal = Removal<TrashQuestion>()
    /// What moved to the Trash since the app opened, on every screen, the last
    /// first.
    private var moved: [TrashedEntry] = []
    /// Why the last one of a kind stayed, or didn't come back.
    private var problems: [AndroidEntry.Kind: String] = [:]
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

    /// Selects an emulator, or a folder of Gradle's, and asks before it goes. An answer about
    /// what runs that comes once another entry is selected asks nothing.
    func askToRemove(_ entry: AndroidEntry) async {
        guard self.removalBlock == nil, entry.goesToTrash else {
            return
        }

        self.select(entry)
        self.problems[entry.kind] = nil
        let use = await self.scan.use(of: entry)
        guard self.current?.path == entry.path, !self.removal.isRemoving else {
            return
        }

        self.removal.ask(TrashQuestion(entry: entry, use: use))
    }

    /// Moves what was asked about to the Trash, and closes the sheet. When
    /// something started that the question didn't say, it asks again instead.
    func remove(_ asked: TrashQuestion) async {
        var again: TrashQuestion?
        await self.removal.run(asked, failure: "") { asked in
            let now = await self.scan.use(of: asked.entry)
            guard asked.use.covers(now) else {
                again = TrashQuestion(entry: asked.entry, use: now, isAgain: true)
                return true
            }

            switch await self.scan.moveToTrash(asked.entry) {
            case let .moved(removed):
                self.moved.insert(TrashedEntry(entry: asked.entry, removed: removed), at: 0)
            case .gone:
                self.problems[asked.entry.kind] = "\(asked.entry.title) was already gone."
            case let .stayed(warning, left):
                if !left.isEmpty {
                    self.moved.insert(TrashedEntry(entry: asked.entry, removed: left), at: 0)
                }
                self.problems[asked.entry.kind] = warning
            }
            return true
        }
        if let again {
            self.removal.ask(again)
        }
    }

    /// "Moved Gradle's caches folder to the Trash, 9 GB.", and which emulators
    /// stayed but for a file; nil when nothing is in the Trash.
    var trashedText: String? {
        let whole = self.trashed.filter(\.isWhole).map(\.entry)
        let parts = self.trashed.map(\.entry).filter { !whole.contains($0) }
        guard !whole.isEmpty else {
            return self.names(parts).map { "Part of \($0) is in the Trash." }
        }

        let size = SizeText.of(kilobytes: whole.reduce(0) { $0 + $1.kilobytes })
        let left = self.names(parts).map { " Part of \($0) is there too." } ?? ""
        return self.names(whole).map { "Moved \($0) to the Trash, \(size).\(left)" }
    }

    /// "Gradle's caches folder", or "2 emulators"; nil for none.
    private func names(_ entries: [AndroidEntry]) -> String? {
        guard entries.count != 1 else {
            return entries[0].trashName
        }

        let several = self.trashedKind == .emulator ? "emulators" : "of Gradle's folders"
        return entries.isEmpty ? nil : "\(entries.count) \(several)"
    }

    /// What the screen showing moved to the Trash since the app opened, the
    /// last first.
    var trashed: [TrashedEntry] {
        self.moved.filter { $0.entry.kind == self.trashedKind }
    }

    /// Why the last one on the screen showing stayed, or didn't come back.
    var problem: String? {
        self.problems[self.trashedKind]
    }

    /// What goes to the Trash from the screen showing.
    private var trashedKind: AndroidEntry.Kind {
        self.window.screen == .androidSDK ? .emulator : .gradleCache
    }

    /// Puts back all that the screen showing moved to the Trash since the app
    /// opened. One that stays there can be tried again.
    func putBack() async {
        let kind = self.trashedKind
        var left = self.trashed
        guard let outcome = await self.scan.putBack(&left) else {
            self.problems[kind] = "Nothing was put back: \(ProductInfo.name) was busy. Try again."
            return
        }

        self.moved = self.moved.filter { $0.entry.kind != kind } + left
        let notice = CleanNotice(outcome) { path in
            self.scan.policy?.tilde(path) ?? path
        }
        self.problems[kind] = notice.isEmpty ? nil : notice.message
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
