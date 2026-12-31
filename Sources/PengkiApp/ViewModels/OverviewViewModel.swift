import Observation
import PengkiKit

/// The overview's own state: the item selected in the chart, the list and
/// the inspector, the list's order, the status line under its title, its
/// clean buttons, and the inspector's Reveal in Finder and Copy Path.
@MainActor
@Observable
final class OverviewViewModel {
    /// The item selected last, which the list may not show, or the last scan
    /// may have left out.
    private var chosen: Item? {
        didSet {
            if self.opened?.item != self.chosen {
                self.opened = nil
            }
        }
    }

    /// The part of the chosen item opened from the biggest things.
    private var opened: OpenedPart?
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

    /// The cache whose items are listed; nil when they all are.
    var family: Family? {
        self.window.screen.family
    }

    /// Whether the list shows the item: always, or only its cache's.
    func isListed(_ item: Item) -> Bool {
        self.family == nil || self.family == item.family
    }

    /// The item the inspector shows; the chart and the list select it. One
    /// the list doesn't show gives way to the biggest it does.
    var selection: Item? {
        if let chosen = self.chosen, self.isListed(chosen), self.scan.scanOrder.contains(chosen) {
            return chosen
        }
        return self.family.flatMap(self.biggest)
    }

    /// Selects the item. One of another cache, as the chart shows them all,
    /// opens its own.
    func select(_ item: Item?) {
        self.chosen = item
        if let item, !self.isListed(item) {
            self.window.show(.cache(item.family))
        }
    }

    /// Selects `item` and points out `part` of it, as opening one of the
    /// biggest things does, until another item is selected. Ticks nothing.
    func open(_ part: ItemPart?, of item: Item) {
        self.select(item)
        self.opened = part.map { OpenedPart(item: item, part: $0) }
    }

    /// What the inspector points out in `row`'s item; nil when no part of it
    /// was opened, or it is gone.
    func pointedOut(in row: ScanRow) -> PointedOut? {
        self.opened.flatMap { $0.item == row.item ? PointedOut($0, in: row) : nil }
    }

    /// The list shows another cache, or all, or a scan ended: what is selected
    /// now stays so, even once a clean leaves another item the biggest.
    func keepSelection() {
        self.chosen = self.selection
    }

    /// Selects the row above or below the selected one, in the list's order,
    /// as an arrow key does, and gives its item, for the list to scroll to.
    func select(_ move: RowMove) -> Item? {
        if let row = move.row(in: self.rows, from: self.selection) {
            self.chosen = row.item
        }
        return self.selection
    }

    /// Opens a cache from the ring or a legend, as its row in the sidebar
    /// does. Picked again, it goes back to them all: the sidebar may be hidden.
    func pick(_ family: Family) {
        self.window.show(self.family == family ? .overview : .cache(family))
    }

    /// The family's biggest item with something to clean, or else its first.
    private func biggest(of family: Family) -> Item? {
        let tally = self.scan.tally
        let rows = tally.live.filter { $0.item.family == family } + tally.ordered.filter { $0.item.family == family }
        return rows.first?.item
    }

    /// A row's or the inspector's Clean: shows the item in the inspector and
    /// asks to clean it.
    func clean(_ item: Item) async {
        self.select(item)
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

    /// Whether something cleaned from `row`'s item before the last scan is
    /// still to put back. Its row says so, or with nothing left to clean
    /// offers it.
    func hasEarlierClean(_ row: ScanRow) -> Bool {
        row.state == .measured && !self.cleaning.earlierCleans(of: row.item).isEmpty
    }

    /// The items on the list with something cleaned before the last scan to
    /// put back, the last cleaned first.
    private var earlierCleanedItems: [Item] {
        self.cleaning.earlierCleanedItems.filter { self.isListed($0) && self.scan.scanOrder.contains($0) }
    }

    /// Above the list: what can be put back from before the last
    /// scan, as its row may be far down the list; nil when nothing can.
    var earlierCleansNote: String? {
        EarlierClean.note(self.earlierCleanedItems.flatMap(self.cleaning.earlierCleans))
    }

    /// Clicking that note: selects the last item cleaned, and gives it, for
    /// the list to scroll to.
    func selectLastCleaned() -> Item? {
        let item = self.earlierCleanedItems.first
        if let item {
            self.select(item)
        }
        return item
    }

    /// A row's Put Back: shows the item in the inspector, which has every
    /// earlier clean, and puts back the last.
    func putBackLastClean(of item: Item) async {
        self.select(item)
        if let clean = self.cleaning.earlierCleans(of: item).first {
            await self.cleaning.putBack(clean, of: item)
        }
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
        self.keepSelection()
        if self.chosen == nil {
            self.chosen = self.scan.tally.ordered.first?.item
        }
    }

    /// The list's rows: while a scan runs, the ones being measured first,
    /// where their counts show without scrolling, by the last scan's size so
    /// they keep their places as they count; then the rest in the chosen
    /// order, which is the whole list once the scan is done.
    var rows: [ScanRow] {
        let listed = self.scan.tally.ordered.filter { self.isListed($0.item) }
        let ordered = self.order.sorted(listed) { self.lastUse(of: $0).lastTouched }
        return ordered.filter { $0.state == .measuring } + ordered.filter { $0.state != .measuring }
    }

    /// While deleting a row's item, how much of it is gone so far. Read
    /// only for the row being cleaned, so the others don't redraw as it counts.
    func removedBytes(of row: ScanRow) -> Int64 {
        row.state == .cleaning ? self.scan.removedBytes(of: row.item) : 0
    }

    /// How far a clean has got with all it deletes of a row's item, folders
    /// that don't count too; nil until it has removed something.
    func cleaningProgress(of row: ScanRow) -> Double? {
        row.state == .cleaning ? row.cleaningProgress(removedInAll: self.scan.removedInAll(of: row.item)) : nil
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

    /// What the ring's bites are drawn from.
    var meal: RingMeal {
        RingMeal(bites: self.ringBites, isCleaning: self.isCleaning, cleanNumber: self.cleanNumber)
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

    /// Drawn in full in the chart: the cache on show, whole, or else the
    /// selected item, or everything when nothing is.
    func isShown(_ item: Item) -> Bool {
        self.family == nil ? self.selection == nil || self.selection == item : self.isListed(item)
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
        StatusText.items(self.listedFacts, order: self.order)
    }

    /// Under a cache's items, the ones Settings leaves out of the scan, so
    /// none is missing without a word. Every other item has a row, even one
    /// with nothing to clean.
    var leftOutNote: String? {
        let scanned = Set(self.rows.map(\.item))
        let leftOut = (self.family?.items ?? []).filter { !scanned.contains($0) }
        guard !leftOut.isEmpty, self.scan.statusFacts.startupError == nil else {
            return nil
        }

        let names = leftOut.count > 2 ? "\(leftOut.count) items" : leftOut.map(\.name).joined(separator: ", ")
        return "Not scanned: \(names). Choose what to scan in Settings."
    }

    /// The scan's facts, counting only the items the list shows.
    private var listedFacts: StatusText.Facts {
        var facts = self.scan.statusFacts
        if self.family != nil {
            facts.items = self.rows.count
            facts.measured = self.rows.count(where: \.wasMeasured)
        }
        return facts
    }

    /// What the scan found, whether Xcode and Simulator are open, and what
    /// this session cleaned. A scan that runs or was stopped is told whole,
    /// whichever cache is on show.
    var statusLine: String {
        let facts = self.scan.statusFacts
        return StatusText.overview(
            facts.isScanning || facts.notMeasured > 0 ? facts : self.listedFacts,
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
