import PengkiKit
import SwiftUI

/// The items, largest first or the longest unused first, and while a scan
/// runs the ones being measured above them: mark, color, name, a
/// proportional bar, size and what can be done with it.
struct ItemsCardView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    @Environment(MarksModel.self) private var marks
    @Environment(\.cardWidth) private var width
    let contrast: ChartContrast
    /// VoiceOver's place in the list.
    @AccessibilityFocusState.Binding var spoken: Item?

    /// The bar is the first column to go when the center column narrows.
    static func showsBar(forWidth width: CGFloat) -> Bool { width >= 600 }

    static let headerHeight: CGFloat = 34
    /// Two lines: the name, and under it when it was last used and its family.
    /// A name too long for one line makes its row taller.
    static let rowHeight: CGFloat = 45
    /// The line under a row that holds a kept folder.
    static let warningHeight: CGFloat = 20

    var body: some View {
        self.table(rows: self.overview.rows, showsBar: Self.showsBar(forWidth: self.width))
            // Its minimum never follows the width it last had.
            .frame(minWidth: 0, maxWidth: .infinity)
            .card()
            // The last row's selection follows the card's corners.
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func table(rows: [ScanRow], showsBar: Bool) -> some View {
        @Bindable var overview = self.overview
        let largest = Double(max(rows.map(\.shownKilobytes).max() ?? 1, 1))
        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("Items").fontWeight(.semibold).layoutPriority(1).accessibilityAddTraits(.isHeader)
                Text(self.overview.itemsNote)
                    .font(.callout)
                    .foregroundStyle(.muted)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Picker("Sort by", selection: $overview.order) {
                    ForEach(ItemsOrder.allCases) { order in
                        Text(order.title).tag(order)
                    }
                }
                .pickerStyle(.menu)
                .buttonStyle(.borderless)
                .fixedSize()
                Button("Mark all") {
                    self.marks.markAll(in: self.overview.family)
                }
                Button("Mark none") {
                    self.marks.markNone(in: self.overview.family)
                }
            }
            .buttonStyle(.link)
            .font(.callout)
            .padding(.horizontal, 14)
            .frame(height: Self.headerHeight)

            VStack(spacing: 0) {
                ForEach(rows) { row in
                    DividedRowView {
                        ItemRowView(
                            row: row,
                            largest: largest,
                            marked: row.isLive && self.marks.marked.contains(row.item),
                            canClean: row.isLive && !self.scan.isScanning && !self.scan.isCleaning,
                            hasEarlierClean: self.overview.hasEarlierClean(row),
                            contrast: self.contrast,
                            showsBar: showsBar,
                            clean: {
                                Task {
                                    await self.overview.clean(row.item)
                                }
                            },
                            putBack: {
                                Task {
                                    await self.overview.putBackLastClean(of: row.item)
                                }
                            },
                        )
                        // A row that moves in the list slides whole, its size too.
                        .geometryGroup()
                        .accessibilityFocused(self.$spoken, equals: row.item)
                    }
                }
            }
            // Space marks the selected row.
            .listKeys("Items", spoken: self.$spoken, move: self.overview.select) {
                self.overview.selection.map(self.marks.toggle)
            }
        }
    }
}

/// One item: its mark, name, bar, size and action. For the keyboard the
/// list is one stop, as a table is, and for VoiceOver each row is one element.
struct ItemRowView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(MarksModel.self) private var marks
    @Environment(KeptFoldersViewModel.self) private var kept
    @Environment(\.appearsActive) private var appearsActive
    let row: ScanRow
    let largest: Double
    /// Whether it is ticked; never while it has nothing to clean.
    let marked: Bool
    let canClean: Bool
    /// Whether something of it cleaned before the last scan can be put back.
    let hasEarlierClean: Bool
    let contrast: ChartContrast
    var showsBar = true
    let clean: () -> Void
    let putBack: () -> Void

    var body: some View {
        let selected = self.overview.selection == self.row.item
        // On the selection color, marks turn white like a table's icons, or a
        // dark blue item would vanish on it.
        let emphasized = selected && self.appearsActive
        let warning = self.kept.warning(for: self.row.item)
        let lastUse = self.overview.lastUse(of: self.row)
        let removed = self.overview.removedBytes(of: self.row)
        let spoken = SpokenRow(
            self.row,
            removedBytes: removed,
            marked: self.marked,
            warning: warning,
            lastUse: lastUse.text,
            hasEarlierClean: self.hasEarlierClean,
        )
        VStack(alignment: .leading, spacing: 0) {
            self.columns(emphasized: emphasized, lastUse: lastUse, removed: removed)
                // Around a name of several lines; one line has as much.
                .padding(.vertical, 5)
                .frame(minHeight: ItemsCardView.rowHeight - 1)
                .fixedSize(horizontal: false, vertical: true)
            if let warning {
                self.warningLine(warning, emphasized: emphasized)
            }
        }
        .padding(.horizontal, 14)
        .tableRowSelection(selected)
        .contentShape(Rectangle())
        .onTapGesture { self.overview.select(self.row.item) }
        // For VoiceOver too it is one element, as a table row is: pressing
        // it selects it, and marking and cleaning are its actions.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken.label)
        .accessibilityValue(spoken.value)
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityAction {
            self.overview.select(self.row.item)
        }
        // VoiceOver lists the last first: Mark, then Clean.
        .accessibilityActions {
            if self.canClean {
                Button("Clean", action: self.clean)
            } else if self.hasEarlierClean, !self.row.isLive, self.overview.canPutBack {
                Button("Put Back", action: self.putBack)
            }
            if self.row.isLive {
                Button(self.marked ? "Unmark" : "Mark") {
                    self.marks.toggle(self.row.item)
                }
            }
        }
        .animation(Motion.animation(.easeInOut(duration: 0.4)), value: self.row.kilobytes)
    }

    /// The mark, the color, the name, the bar, the size and what can be done.
    private func columns(emphasized: Bool, lastUse: LastUse, removed: Int64) -> some View {
        HStack(spacing: 12) {
            Toggle("Mark \(self.row.item.name) for cleaning", isOn: Binding(
                get: { self.marked },
                set: { self.marks.setMarked(self.row.item, $0) },
            ))
            .toggleStyle(.checkbox)
            .labelsHidden()
            .disabled(!self.row.isLive)
            // The list is the stop, and Space ticks the selected row.
            .focusable(false)

            DotView(color: emphasized ? .white : Palette.color(self.row.item))

            Button {
                self.overview.select(self.row.item)
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    self.name
                    // Each note shows whole or not at all: cut down beside
                    // the label in a narrow window, it was stray letters.
                    // The family is the first left out: it never changes. What
                    // doesn't count yet is the last: nothing else tells of it.
                    let notes = [self.row.item.family.name, self.row.uncountedNote]
                    ViewThatFits(in: .horizontal) {
                        if self.hasEarlierClean, self.row.isLive {
                            self.caption(lastUse, notes: notes + ["some to put back"])
                        }
                        self.caption(lastUse, notes: notes)
                        self.caption(lastUse, notes: [self.row.uncountedNote])
                        self.caption(self.row.uncountedNote == nil ? lastUse : nil, notes: [self.row.uncountedNote])
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // The list is the stop, and the arrows select.
            .focusable(false)

            if self.showsBar {
                ThinBarView(
                    fraction: Double(
                        self.row.state == .cleaning
                            ? self.row.leftKilobytes(removedBytes: removed)
                            : self.row.shownKilobytes,
                    ) / self.largest,
                    color: emphasized ? .white : self.barColor,
                )
                .frame(width: 120)
            }

            Text(self.sizeText(removed: removed))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(self.row.isLive ? AnyShapeStyle(.primary) : AnyShapeStyle(.muted))
                .help(self.row.showsPrevious ? "From the last scan" : "")
                .lineLimit(1)
                .inPlaceAtOnce(as: self.sizeText(removed: removed))
                .frame(width: 64, alignment: .trailing)

            RowActionView(
                row: self.row,
                removedBytes: removed,
                canClean: self.canClean,
                clean: self.clean,
                canPutBack: self.overview.canPutBack,
                putBack: self.hasEarlierClean ? self.putBack : nil,
            )
            .frame(width: 84, alignment: .trailing)
        }
    }

    /// Under the name, in yellow: a folder of it holds a git repository.
    private func warningLine(_ warning: String, emphasized: Bool) -> some View {
        HStack(spacing: 6) {
            // A dark mark on the yellow, as a caution sign, in either appearance.
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.black, StatusColor.caution.color)
                .accessibilityHidden(true)
            Text(warning)
                .foregroundStyle(emphasized ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .font(.caption)
        // Under the name: past the mark, the color and their gaps.
        .padding(.leading, 48)
        .frame(height: ItemsCardView.warningHeight, alignment: .top)
    }

    private var name: some View {
        WholeNameView(name: self.row.result?.label ?? self.row.item.name)
            .fontWeight(.medium)
    }

    /// Under the name: when it was last used, on a badge when that is worth
    /// a look, then its family, what doesn't count yet and what can be put
    /// back: "used 3 days ago · Xcode · 1.2 GB more not counted yet".
    private func caption(_ lastUse: LastUse?, notes: [String?]) -> some View {
        let status = StatusColor(lastUse: lastUse?.recency)
        let notes = notes.compactMap(\.self)
        return HStack(spacing: 6) {
            if let text = lastUse?.text {
                BadgeView(text: text, status: status)
            }
            ForEach(notes, id: \.self) { note in
                // Plain words would run into each other; a badge ends by itself.
                if note != notes.first || (lastUse?.text != nil && !status.hasBadge) {
                    self.captionText("·")
                }
                self.captionText(note)
            }
        }
    }

    private func captionText(_ words: String) -> some View {
        Text(words)
            .font(.caption)
            .foregroundStyle(.muted)
            .lineLimit(1)
    }

    private var barColor: Color {
        switch self.row.state {
        case .cleaned,
             .cleaning:
            self.contrast.cleaned
        case .measuring:
            Palette.color(self.row.item).opacity(self.contrast.measuring)
        case .waiting,
             .notMeasured:
            Palette.color(self.row.item).opacity(self.contrast.lastScan)
        case .measured:
            Palette.color(self.row.item)
        }
    }

    private func sizeText(removed: Int64) -> String {
        switch self.row.state {
        case .waiting:
            self.row.showsPrevious && self.row.shownKilobytes > 0
                ? SizeText.of(kilobytes: self.row.shownKilobytes)
                : ""
        case .notMeasured:
            ""
        case .measuring:
            self.row.progressBytes > 0 ? SizeText.of(bytes: self.row.progressBytes) : ""
        case .cleaning:
            SizeText.of(kilobytes: self.row.leftKilobytes(removedBytes: removed))
        case .cleaned:
            SizeText.of(kilobytes: self.row.kilobytes)
        case .measured:
            if !self.row.sizeKnown, self.row.kilobytes == 0 {
                "Unknown"
            } else if self.row.result?.isEmpty ?? true {
                "none"
            } else {
                SizeText.of(kilobytes: self.row.kilobytes)
            }
        }
    }
}

/// The trailing cell of a row: what can be done now, or what is happening.
struct RowActionView: View {
    let row: ScanRow
    /// While deleting, how much of it is gone so far.
    let removedBytes: Int64
    let canClean: Bool
    let clean: () -> Void
    let canPutBack: Bool
    /// Puts back what was cleaned before the last scan; nil when nothing was.
    let putBack: (() -> Void)?

    var body: some View {
        switch self.row.state {
        case .waiting:
            Text("Waiting").font(.caption).foregroundStyle(.muted)
        case .measuring:
            PulsingView { Text("Measuring").font(.caption).foregroundStyle(.muted) }
        case .notMeasured:
            Text("Not measured").font(.caption).foregroundStyle(.muted)
        case .cleaning:
            if let progress = self.row.cleaningProgress(removedBytes: self.removedBytes) {
                ProgressView(value: progress).progressViewStyle(.circular).controlSize(.small)
            } else {
                ProgressView().controlSize(.small)
            }
        case .cleaned:
            Text(self.row.canPutBack ? "In Trash" : "Deleted")
                .font(.caption.weight(.semibold))
                .foregroundStyle(StatusColor.done.words)
        case .measured:
            if self.row.isLive {
                Button("Clean", action: self.clean)
                    .controlSize(.small)
                    .rowControl()
                    .disabled(!self.canClean)
                    // The list is the stop: mark the row and press Return,
                    // or use the inspector's Clean.
                    .focusable(false)
            } else if let putBack {
                Button("Put Back", action: putBack)
                    .controlSize(.small)
                    .rowControl()
                    .disabled(!self.canPutBack)
                    // The list is the stop: the inspector has it too.
                    .focusable(false)
            } else {
                // Takes the button's place: with nothing here the row would
                // have no such column, and the others would move into it.
                Color.clear
            }
        }
    }
}

/// Fades its content in and out while it is shown.
struct PulsingView<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder let content: Content

    var body: some View {
        if self.reduceMotion {
            self.content
        } else {
            PhaseAnimator([0.35, 1.0]) { opacity in
                self.content.opacity(opacity)
            } animation: { _ in
                .easeInOut(duration: 0.6)
            }
        }
    }
}
