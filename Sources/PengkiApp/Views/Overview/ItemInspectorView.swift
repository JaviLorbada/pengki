import PengkiKit
import SwiftUI

/// The selected item: what it is, where it lives, what cleaning it does, and
/// for DerivedData what is inside.
struct ItemInspectorView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan

    var body: some View {
        if let item = overview.selection, let row = scan.rows[item] {
            ScrollViewReader { proxy in
                ScrollView {
                    // A fresh one per item, so a list expanded for one item
                    // starts short for the next.
                    ItemDetailsView(row: row)
                        .id(item)
                        // Its width changes only when a scroll bar that always
                        // shows takes its room. Lines wrap then, and would push
                        // the opened one back under the button.
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _ in
                            proxy.scrollTo(OpenedLineID())
                        }
                }
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .safeAreaBar(edge: .bottom) {
                    InspectorActionView(row: row)
                        .padding(18)
                }
                // A part opened from the biggest things comes whole into view,
                // over the button. Only as the inspector shows, which it does
                // anew for it: a scan that ends later leaves the scroll alone.
                .onAppear {
                    proxy.scrollTo(OpenedLineID())
                }
            }
        } else {
            ContentUnavailableView(
                "Nothing selected",
                systemImage: "sidebar.trailing",
                description: Text("Select an item to see what it holds."),
            )
        }
    }
}

/// Everything the inspector says about one item.
struct ItemDetailsView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    @Environment(CleaningModel.self) private var cleaning
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let row: ScanRow
    /// Whether the Where list shows every path rather than the first few.
    @State private var showsAllPaths = false

    static let pathsShown = 8

    var body: some View {
        let item = self.row.item
        let pointedOut = self.overview.pointedOut(in: self.row)
        VStack(alignment: .leading, spacing: 14) {
            self.header(self.row)
            EarlierCleansView(item: item)
            self.location(self.row, pointedOut)
            VStack(alignment: .leading, spacing: 5) {
                EyebrowView(text: "What happens", isHeading: true)
                if let cost = self.row.cleaningCost {
                    Text(cost.line)
                        .font(.callout.weight(.medium))
                }
                Text(item.whatHappens)
                    .font(.callout)
                    .foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Shown empty too after its parts went, to say so and put them back.
            if let result = row.shownResult, row.showsLists,
               row.showsParts || self.cleaning.lastPartsClean(of: item) != nil
            {
                PartsListView(
                    result: result,
                    color: Palette.color(item),
                    pointedOut: pointedOut,
                    selectable: self.row.result != nil && [.measured, .cleaning].contains(self.row.state),
                )
            }
            KeptListView(item: item, pointedOut: pointedOut)
            UnrecognizedListView(item: item)
        }
        .padding(.horizontal, 18)
        .padding(.top, WindowLayout.inspectorTopPadding)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func header(_ row: ScanRow) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                DotView(color: Palette.color(row.item.family))
                EyebrowView(text: row.item.family.name)
            }
            Text(row.shownResult?.label ?? row.item.name)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(self.heroSize(row))
                    .font(.largeTitle.weight(.bold))
                    .monospacedDigit()
                let done = row.state == .cleaned
                Text(self.stateWord(row))
                    .font(.callout.weight(.medium))
                    .foregroundStyle(done ? AnyShapeStyle(StatusColor.done.words) : AnyShapeStyle(.muted))
            }
            // Read together: "204.8 GB, reclaimable".
            .accessibilityElement(children: .combine)
            let lastUse = self.overview.lastUse(of: row)
            if let text = lastUse.text {
                BadgeView(text: text, status: StatusColor(lastUse: lastUse.recency))
            }
        }
    }

    private func location(_ row: ScanRow, _ pointedOut: PointedOut?) -> some View {
        let paths = row.shownResult?.paths ?? []
        let isOpened = { (path: String) in pointedOut?.isLine(.folder(path), of: .paths) ?? false }
        let first = FirstRows(paths, limit: self.showsAllPaths ? nil : Self.pathsShown, always: isOpened)
        return VStack(alignment: .leading, spacing: 5) {
            EyebrowView(text: "Where", isHeading: true)
            Text(row.shownResult?.location ?? "")
                .font(.caption.monospaced())
                .foregroundStyle(.muted)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            // A build item's folders are listed with their sizes further down.
            // One path alone needs no list, unless it is the one opened: the
            // text above names the item's places, not which of them is left.
            if row.showsPaths || pointedOut?.list == .paths {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(first.shown, id: \.self) { path in
                        let isOpened = isOpened(path)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(self.scan.tilde(path))
                                .font(.caption2.monospaced())
                                .foregroundStyle(.muted)
                                .fixedSize(horizontal: false, vertical: true)
                            if isOpened, let pointedOut {
                                OpenedNoteView(pointedOut: pointedOut, item: row.item)
                            }
                        }
                        .padding(.vertical, isOpened ? 4 : 0)
                        .openedLine(isOpened)
                        .contextMenu {
                            FolderMenuView(path: path)
                        }
                    }
                    if !first.rest.isEmpty || (self.showsAllPaths && paths.count > Self.pathsShown) {
                        Button(self.showsAllPaths ? "Show fewer" : "and \(first.rest.count) more") {
                            withAnimation(self.reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                                self.showsAllPaths.toggle()
                            }
                        }
                        .buttonStyle(.link)
                        .font(.caption2)
                        .accessibilityHint(
                            self.showsAllPaths
                                ? "Hides all but the first \(Self.pathsShown) paths"
                                : "Shows every path",
                        )
                    }
                }
            }
            self.reveal(row)
        }
    }

    /// Reveal in Finder: the item's folder, or, when it is in several, a
    /// menu of them to reveal one at a time, as Finder opens a window for each.
    @ViewBuilder
    private func reveal(_ row: ScanRow) -> some View {
        if let result = row.shownResult, result.paths.count > 1 {
            Menu("Reveal in Finder") {
                ForEach(self.overview.revealMenu(of: result).choices) { choice in
                    Button {
                        self.overview.reveal(choice.path)
                    } label: {
                        Text(choice.name)
                        Text(choice.place)
                    }
                }
            }
            .menuStyle(.button)
            .buttonStyle(.link)
            .font(.callout)
            .fixedSize()
        } else if let path = row.shownResult?.paths.first {
            Button("Reveal in Finder") {
                self.overview.reveal(path)
            }
            .buttonStyle(.link)
            .font(.callout)
        }
    }

    private func heroSize(_ row: ScanRow) -> String {
        switch row.state {
        case .waiting:
            row.showsPrevious ? SizeText.of(kilobytes: row.shownKilobytes) : "–"
        case .notMeasured:
            "–"
        case .measuring:
            SizeText.of(bytes: row.progressBytes)
        case .measured:
            !row.sizeKnown && row.kilobytes == 0 ? "?" : SizeText.of(kilobytes: row.kilobytes)
        case .cleaning:
            SizeText.of(kilobytes: row.leftKilobytes(removedBytes: self.overview.removedBytes(of: row)))
        case .cleaned:
            SizeText.of(kilobytes: row.kilobytes)
        }
    }

    private func stateWord(_ row: ScanRow) -> String {
        switch row.state {
        case .waiting:
            row.showsPrevious ? "last scan, waiting" : "waiting"
        case .measuring:
            "measuring"
        case .notMeasured:
            "not measured"
        case .cleaning:
            row.cleaningProgress(removedBytes: self.overview.removedBytes(of: row)) == nil
                ? "cleaning"
                : "left to delete"
        case .cleaned:
            row.canPutBack ? "in Trash" : "deleted"
        case .measured:
            if !row.sizeKnown, row.kilobytes == 0 {
                "size unknown"
            } else if row.result?.isEmpty ?? true {
                row.onlyRecentChange == nil ? "nothing to clean" : "nothing to clean yet"
            } else {
                "reclaimable"
            }
        }
    }
}

/// The inspector's bottom button: Clean, Put back, a disabled Measuring, or
/// Stop Checking while ticked folders are searched for git repositories.
struct InspectorActionView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    @Environment(MarksModel.self) private var marks
    @Environment(CleaningModel.self) private var cleaning
    let row: ScanRow

    var body: some View {
        let item = self.row.item
        let parts = self.row.hasPartsToClean ? self.marks.markedParts(of: item) : []
        let folders = self.marks.markedFolders(of: item)
        switch self.row.state {
        case .waiting,
             .measuring:
            self.wide(Button("Measuring") {}.buttonStyle(.prominentAction).disabled(true))
        case .measured where self.cleaning.isChecking && !folders.isEmpty:
            self.wide(
                Button("Stop Checking") {
                    self.cleaning.stopChecking()
                }
                .buttonStyle(.glass)
                .help("Pengki is looking for git repositories in the folders you ticked"),
            )
        case .measured where !parts.isEmpty || !folders.isEmpty:
            let ticked = CleanPrompt.tickedSummary(
                parts,
                kilobytes: self.scan.kilobytes(of: parts, in: item),
                folders: folders.count,
                in: item,
            )
            self.wide(
                Button("Clean \(ticked)") {
                    Task {
                        await self.overview.cleanMarkedParts(of: item)
                    }
                }
                .buttonStyle(.prominentAction)
                .disabled(self.scan.isScanning || self.scan.isCleaning),
            )
        case .measured where self.row.isLive:
            self.wide(
                Button("Clean \(self.row.item.shortName)") {
                    Task {
                        await self.overview.clean(self.row.item)
                    }
                }
                .buttonStyle(.prominentAction)
                .disabled(self.scan.isScanning || self.scan.isCleaning),
            )
        case .cleaning:
            self.wide(Button("Cleaning") {}.buttonStyle(.glass).disabled(true))
        case .cleaned where self.row.canPutBack:
            self.wide(
                Button("Put Back") {
                    Task {
                        await self.overview.putBack(self.row.item)
                    }
                }
                .buttonStyle(.glass)
                .disabled(!self.overview.canPutBack)
                .help("Move it from the Trash back where it was"),
            )
        default:
            EmptyView()
        }
    }

    private func wide(_ button: some View) -> some View {
        button
            .controlSize(.large)
            .frame(maxWidth: .infinity)
    }
}
