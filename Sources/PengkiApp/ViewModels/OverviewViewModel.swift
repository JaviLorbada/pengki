import Observation
import PengkiKit

/// The overview's own state: the item selected in the chart, the list and
/// the inspector, the list's order, the status line under its title, its
/// clean buttons, and the inspector's Reveal in Finder and Copy Path.
@MainActor
@Observable
final class OverviewViewModel {
    /// The item the inspector shows; the chart and the list select it.
    private(set) var selection: Item?
    /// The list's order; its header's picker sets it, and the preferences
    /// keep it for the next launch.
    var order: ItemsOrder {
        get { self.preferences.itemsOrder }
        set { self.preferences.itemsOrder = newValue }
    }

    private let window: any Navigation
    private let scan: any ScanResults
    private let cleaning: any Cleaning
    private let totals: any CleaningTotals
    private let apps: any RunningApps
    private let preferences: Preferences
    private let finder: any FileRevealing
    private let pasteboard: any TextCopying

    init(
        window: any Navigation,
        scan: any ScanResults,
        cleaning: any Cleaning,
        totals: any CleaningTotals,
        apps: any RunningApps,
        preferences: Preferences,
        finder: any FileRevealing,
        pasteboard: any TextCopying,
    ) {
        self.window = window
        self.scan = scan
        self.cleaning = cleaning
        self.totals = totals
        self.apps = apps
        self.preferences = preferences
        self.finder = finder
        self.pasteboard = pasteboard
    }

    func select(_ item: Item?) {
        self.selection = item
    }

    /// Selects the row above or below the selected one, in the list's order,
    /// as an arrow key does, and gives its item, for the list to scroll to.
    func select(_ move: RowMove) -> Item? {
        if let row = move.row(in: self.rows, from: self.selection) {
            self.selection = row.item
        }
        return self.selection
    }

    /// Selects the biggest item of a family, on the overview.
    func pick(_ family: Family) {
        self.window.show(.overview)
        let tally = self.scan.tally
        if let biggest = tally.live.first(where: { $0.item.family == family }) ?? tally.ordered
            .first(where: { $0.item.family == family })
        {
            self.selection = biggest.item
        }
    }

    /// A row's or the inspector's Clean: shows the item in the inspector and
    /// asks to clean it.
    func clean(_ item: Item) async {
        self.selection = item
        await self.cleaning.requestClean([item])
    }

    /// The footer's Clean marked: asks to clean the ticked items.
    func clean(_ items: [Item]) async {
        await self.cleaning.requestClean(items)
    }

    /// The inspector's Clean when parts of `item` are ticked: asks to clean them.
    func cleanMarkedParts(of item: Item) async {
        await self.cleaning.requestCleanParts(of: item)
    }

    /// Whether the inspector's Put Back can be used, for an item or its parts:
    /// not while a scan, a clean or the removal of something else runs.
    var canPutBack: Bool {
        self.scan.canBeginCleaning
    }

    /// The inspector's Put Back.
    func putBack(_ item: Item) async {
        await self.cleaning.putBack(item)
    }

    /// The inspector's Reveal in Finder, for one of the item's folders.
    func reveal(_ path: String) {
        self.finder.reveal(path)
    }

    /// A folder's Copy Path: its whole path, without a `~`, as Finder copies it.
    func copyPath(_ path: String) {
        self.pasteboard.copy(path)
    }

    /// The folders Reveal in Finder offers when an item is in several.
    func revealMenu(of result: ItemResult) -> RevealMenu {
        RevealMenu(result) { self.scan.tilde($0) }
    }

    /// Selects the biggest item when nothing is selected, as a scan ends.
    func selectFirstIfNone() {
        if self.selection == nil {
            self.selection = self.scan.tally.ordered.first?.item
        }
    }

    /// The list's rows: while a scan runs, the ones being measured first,
    /// where their counts show without scrolling, by the last scan's size so
    /// they keep their places as they count; then the rest in the chosen
    /// order, which is the whole list once the scan is done.
    var rows: [ScanRow] {
        let ordered = self.order.sorted(self.scan.tally.ordered) { self.lastUse(of: $0).lastTouched }
        return ordered.filter { $0.state == .measuring } + ordered.filter { $0.state != .measuring }
    }

    /// While deleting a row's item, how much of it is gone so far. Read
    /// only for the row being cleaned, so the others don't redraw as it counts.
    func removedBytes(of row: ScanRow) -> Int64 {
        row.state == .cleaning ? self.scan.removedBytes(of: row.item) : 0
    }

    /// The ring's total: the space to reclaim, counting down while a clean
    /// deletes an item. Kept out of `Tally`, so the totals, the segments
    /// and the legend move only as an item starts or ends; only the ring's
    /// total reads it.
    var leftKilobytes: Int64 {
        let gone = self.going.map { $0.kilobytes - $0.leftKilobytes(removedBytes: self.removedBytes(of: $0)) } ?? 0
        return self.settledKilobytes - gone
    }

    /// The ring's total with the item a clean deletes still whole: it moves
    /// as an item ends, not while one counts down.
    var settledKilobytes: Int64 {
        self.scan.tally.reclaimableKilobytes
    }

    /// Whether the total is counting down with the item a clean deletes,
    /// rather than whole again once it ends, gone or not.
    var isCountingDown: Bool {
        self.leftKilobytes != self.settledKilobytes
    }

    /// A clean runs, and the ring keeps its segments in place.
    var isCleaning: Bool {
        self.scan.isCleaning
    }

    /// The clean that runs, or ran last, by number: the bites of each are its own.
    var cleanNumber: Int {
        self.scan.cleansBegun
    }

    /// The segments a clean eats, the one it deletes as far as it has got.
    /// Kept out of `Tally` like `leftKilobytes`: only the bites read it.
    var ringBites: [RingBite] {
        let bites = self.scan.tally.ringBites
        return self.going.map { going in
            bites.map { $0.item == going.item ? $0.eating(self.progress(of: going)) : $0 }
        } ?? bites
    }

    /// The blocks a clean eats, in the same way.
    var blockBites: [BlockBite] {
        let bites = self.scan.tally.blockBites
        return self.going.map { going in
            bites.map { $0.item == going.item ? $0.eating(self.progress(of: going)) : $0 }
        } ?? bites
    }

    /// How far a clean has got with the row it deletes, up to 1.
    private func progress(of row: ScanRow) -> Double {
        row.cleaningProgress(removedBytes: self.removedBytes(of: row)) ?? 0
    }

    /// The row a clean is deleting, unless none of what the scan measured goes.
    private var going: ScanRow? {
        self.scan.tally.rows.first { $0.state == .cleaning && !$0.losesNothingMeasured }
    }

    /// Drawn in full in the chart: nothing is selected, or this is.
    func isShown(_ item: Item) -> Bool {
        self.selection == nil || self.selection == item
    }

    /// When a row's item was last used, or that it is in use now.
    func lastUse(of row: ScanRow) -> LastUse {
        LastUse(
            row: row,
            running: self.apps.running,
            now: self.scan.statusFacts.now,
            unusedAfter: self.preferences.staleDays,
        )
    }

    /// When one of an item's parts was last used, or that it is in use now.
    func lastUse(of part: ItemPart, in result: ItemResult) -> LastUse {
        LastUse(
            part: part,
            of: result,
            running: self.apps.running,
            now: self.scan.statusFacts.now,
            unusedAfter: self.preferences.staleDays,
        )
    }

    /// Beside the list's title: how far the scan has got, or how many items
    /// and in what order.
    var itemsNote: String {
        StatusText.items(self.scan.statusFacts, order: self.order)
    }

    /// What the scan found, whether Xcode and Simulator are open, and what
    /// this session cleaned.
    var statusLine: String {
        StatusText.overview(
            self.scan.statusFacts,
            runningApps: self.apps.running,
            trashedKilobytes: self.totals.trashedThisSession,
            deletedKilobytes: self.totals.deletedThisSession,
        )
    }

    /// The status line, and for a development build what it was built
    /// from, so an old bundle can't pass for the latest.
    var subtitle: String {
        [self.statusLine, BuildIdentity.current.statusNote].compactMap(\.self).joined(separator: " ")
    }
}
