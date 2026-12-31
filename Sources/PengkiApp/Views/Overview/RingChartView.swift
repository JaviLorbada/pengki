import Charts
import PengkiKit
import SwiftUI

/// Two concentric rings: families inside, their items outside, with the
/// reclaimable total in the hole. Unmeasured items are drawn in a faint tone
/// so the ring is whole from the start and fills in.
struct RingChartView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    let contrast: ChartContrast

    /// The ring's diameter: 240 points when there is room, down to 150 in
    /// the narrowest center column, so the legend keeps its share.
    static func diameter(forWidth width: CGFloat) -> CGFloat {
        min(240, max(150, (width - 20) * 0.45))
    }

    /// The space between the ring and its legend.
    private static func gap(forWidth width: CGFloat) -> CGFloat {
        self.diameter(forWidth: width) < 200 ? 18 : 28
    }

    /// What the ring leaves its legend.
    static func legendWidth(forWidth width: CGFloat) -> CGFloat {
        width - self.diameter(forWidth: width) - self.gap(forWidth: width)
    }

    /// Sized from the width it is given, never from what it last had: a view
    /// whose minimum follows its current width makes the window grow without end.
    var body: some View {
        GeometryReader { proxy in
            self.content(width: proxy.size.width)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func content(width: CGFloat) -> some View {
        let diameter = Self.diameter(forWidth: width)
        let shares = self.itemShares
        return HStack(spacing: Self.gap(forWidth: width)) {
            ZStack {
                RingView(segments: self.outerSegments(shares), innerRatio: 0.75, contrast: self.contrast) {
                    self.select($0)
                }
                // Handed over to RingBiteView at once, so the two never fade over
                // each other: Charts can draw a segment twice as bright while
                // it fades. Nothing else in it moves until the clean ends.
                .transaction { transaction in
                    if self.scan.isCleaning {
                        transaction.animation = nil
                    }
                }
                .overlay {
                    RingBitesView(
                        contrast: self.contrast,
                        innerRatio: 0.75,
                        look: self.look(of:),
                        meal: { self.overview.meal },
                    )
                }
                .frame(width: diameter, height: diameter)
                RingView(segments: self.innerSegments(shares), innerRatio: 0.786, contrast: self.contrast) {
                    self.select($0)
                }
                .frame(width: diameter * 0.7, height: diameter * 0.7)
                VStack(spacing: 2) {
                    RingTotalView(fontSize: diameter < 200 ? 22 : 30)
                    Text(
                        self.scan.isScanning
                            ? (self.scan.tally.showsPrevious ? "updating" : "found so far")
                            : "reclaimable",
                    )
                    .font(diameter < 200 ? .caption : .callout)
                    .foregroundStyle(.muted)
                }
                .frame(width: diameter * 0.5)
                .allowsHitTesting(false)
            }
            .frame(width: diameter, height: diameter)
            .accessibilityHidden(true)
            // The ring closes up around what is left once a clean ends. Before
            // the segments' own: of two that move the chart, the nearest wins.
            .animation(self.scan.isCleaning ? nil : Motion.closing, value: self.scan.isCleaning)
            // Moves as the segments do, not as the total counts down during a clean.
            .animation(Motion.animation(.easeInOut(duration: 0.4)), value: shares)
            .animation(Motion.animation(.easeInOut(duration: 0.25)), value: self.overview.selection)
            .animation(Motion.animation(.easeInOut(duration: 0.25)), value: self.overview.family)
            .overlay { self.spokenRing }

            FamilyLegendView(contrast: self.contrast, width: Self.legendWidth(forWidth: width))
                .frame(maxWidth: .infinity)
        }
    }

    /// The ring as VoiceOver reads it, on a clear view of its size:
    /// `accessibilityChildren` builds the view it modifies a second time,
    /// which on the ring itself was both charts and the total.
    private var spokenRing: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            // A group has no value on macOS, so its name says the size.
            .accessibilityLabel("Reclaimable space, \(SizeText.of(kilobytes: self.scan.tally.reclaimableKilobytes))")
            .accessibilityChildren { self.segmentElements }
    }

    /// Each family, then its items, with their sizes, as VoiceOver reads the ring.
    private var segmentElements: some View {
        ForEach(Family.allCases) { family in
            Rectangle()
                .accessibilityLabel(self.familyLabel(family))
                .accessibilityAddTraits(self.overview.family == family ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { self.overview.pick(family) }
            ForEach(family.items.filter { self.scan.rows[$0] != nil }) { item in
                let row = self.scan.rows[item]
                Rectangle()
                    .accessibilityLabel("\(item.name), \(row.map { SizeText.of(kilobytes: $0.shownKilobytes) } ?? "")")
                    .accessibilityAddTraits(self.overview.selection == item ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { self.overview.select(item) }
            }
        }
    }

    /// "Xcode, 143 MB", or "not measured" before the scan reaches it.
    private func familyLabel(_ family: Family) -> String {
        let size = self.scan.tally.measuredKilobytes(of: family).map { SizeText.of(kilobytes: $0) }
        return "\(family.name), \(size ?? "not measured")"
    }

    private func select(_ id: String) {
        if let item = Item(rawValue: id) {
            self.overview.select(item)
        } else if let family = Family(rawValue: id) {
            self.overview.pick(family)
        }
    }

    private var selectedFamily: Family? {
        self.overview.family ?? self.overview.selection?.family
    }

    /// Each item's share of the ring, from its chart weight scaled so small
    /// items stay visible (`ChartScale`).
    private var itemShares: [Item: Double] {
        let rows = Family.allCases.flatMap { $0.items.compactMap { self.scan.rows[$0] } }
        let shares = ChartScale.shares(rows.map { self.scan.tally.chartWeight($0) })
        return Dictionary(uniqueKeysWithValues: zip(rows.map(\.item), shares))
    }

    /// Items grouped by family, in palette order so segments keep their places.
    private func outerSegments(_ shares: [Item: Double]) -> [RingView.Segment] {
        Family.allCases.flatMap { family in
            family.items.flatMap { item -> [RingView.Segment] in
                guard let row = scan.rows[item] else {
                    return []
                }

                let weight = shares[item] ?? 0
                let eaten = self.scan.tally.eatenWeight(of: row, in: weight)
                let segment = RingView.Segment(
                    id: item.rawValue,
                    weight: weight - (eaten ?? 0),
                    color: self.color(for: row),
                )
                // Its own place for what the bites are drawn on, which closes up once
                // the clean ends. Always there, for the reason `RingView.drawn` gives.
                return [RingView.Segment(id: "\(item.rawValue) eaten", weight: eaten ?? 0, color: .clear), segment]
            }
        }
    }

    /// Each family as the sum of its items' shares, so it spans exactly its
    /// items in the outer ring.
    private func innerSegments(_ shares: [Item: Double]) -> [RingView.Segment] {
        Family.allCases.map { family in
            let rows = family.items.compactMap { self.scan.rows[$0] }
            let weight = rows.reduce(0) { $0 + (shares[$1.item] ?? 0) }
            let measured = rows.contains { $0.wasMeasured || $0.isCounting }
            let previousOnly = self.scan.tally.familyShowsPrevious(family)
            let reclaimable = rows.filter { $0.isLive || $0.state == .cleaned }
            let allCleaned = !reclaimable.isEmpty && reclaimable.allSatisfy { $0.state == .cleaned }
            let color: Color = if previousOnly {
                Palette.color(family).opacity(self.contrast.lastScan)
            } else if !measured {
                self.contrast.placeholder
            } else if allCleaned {
                self.contrast.cleaned
            } else if self.selectedFamily == nil || self.selectedFamily == family {
                Palette.color(family)
            } else {
                Palette.color(family).opacity(self.contrast.dimmed)
            }
            return RingView.Segment(id: family.rawValue, weight: weight, color: color)
        }
    }

    /// How the item's segment looked before the clean got to it.
    private func look(of item: Item) -> (color: Color, alpha: Double) {
        (color: Palette.color(item), alpha: self.overview.isShown(item) ? 1 : self.contrast.dimmed)
    }

    private func color(for row: ScanRow) -> Color {
        switch row.state {
        case .measuring where row.isCounting:
            return Palette.color(row.item).opacity(self.contrast.measuring)
        case .waiting where row.showsPrevious:
            return Palette.color(row.item).opacity(self.contrast.lastScan)
        case .waiting,
             .measuring,
             .notMeasured:
            return self.contrast.placeholder
        case .cleaning where row.share?.isWhole ?? true,
             .measured where row.share?.isWhole ?? false,
             .cleaned:
            // Drawn over the chart while a clean takes it, then gone.
            return .clear
        case .cleaning,
             .measured:
            if self.overview.isShown(row.item) {
                return Palette.color(row.item)
            }
            return Palette.color(row.item).opacity(self.contrast.dimmed)
        }
    }
}

/// One ring of sectors. Clicking a sector reports its id; the pointer passing
/// over one does nothing.
struct RingView: View {
    struct Segment: Identifiable {
        let id: String
        let weight: Double
        let color: Color
    }

    let segments: [Segment]
    let innerRatio: Double
    let contrast: ChartContrast
    let onSelect: (String) -> Void

    /// The segments, and a whole one in their place while none has a size,
    /// which stays at 0 the rest of the time: Charts crashes when a sector
    /// leaves the chart, without animation, while the others still move.
    private var drawn: [Segment] {
        let isEmpty = !self.segments.contains { $0.weight > 0 }
        return self.segments + [Segment(id: "empty", weight: isEmpty ? 1 : 0, color: self.contrast.placeholder)]
    }

    var body: some View {
        Chart(self.drawn) { segment in
            SectorMark(
                angle: .value("Size", segment.weight),
                innerRadius: .ratio(self.innerRatio),
                angularInset: self.contrast.ringGap,
            )
            .foregroundStyle(segment.color)
            .cornerRadius(2)
        }
        .chartLegend(.hidden)
        // Not `chartAngleSelection`, which on a Mac follows the pointer.
        .chartOverlay { chart in
            Color.clear
                .contentShape(.rect)
                .gesture(SpatialTapGesture().onEnded { click in
                    self.select(chart.value(atAngle: chart.angle(at: click.location), as: Double.self))
                })
        }
        // The corners of the inner ring's chart leave the outer ring its clicks.
        .contentShape(Circle())
    }

    /// Reports the segment at `value`, how far round the ring the click was,
    /// counted in weight.
    private func select(_ value: Double?) {
        guard let value else {
            return
        }

        var running = 0.0
        for segment in self.drawn where segment.weight > 0 {
            running += segment.weight
            if value <= running {
                if segment.id != "empty" {
                    self.onSelect(segment.id)
                }
                break
            }
        }
    }
}

/// A thin stacked bar of the families, and one line per family with its share and size.
///
/// The bar draws the families as the ring does, with small ones larger
/// (`ChartScale`); the percentages and sizes are exact.
struct FamilyLegendView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    let contrast: ChartContrast
    /// The room it has: the shares show where every name is whole beside them.
    let width: CGFloat

    var body: some View {
        let total = Double(max(scan.tally.reclaimableKilobytes, 1))
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { proxy in
                let shares = self.scan.tally.familyChartShares
                let live = Family.allCases.filter { (shares[$0] ?? 0) > 0 }
                let gaps = CGFloat(max(live.count - 1, 0)) * 2
                HStack(spacing: 2) {
                    if live.isEmpty {
                        Capsule().fill(self.contrast.placeholder)
                    }
                    ForEach(live) { family in
                        Rectangle()
                            .fill(Palette.color(family))
                            .frame(width: max(0, proxy.size.width - gaps) * (shares[family] ?? 0))
                    }
                }
                .clipShape(Capsule())
            }
            .frame(height: 8)

            VStack(spacing: 0) {
                ForEach(Family.allCases) { family in
                    let kilobytes = self.scan.tally.kilobytes(of: family)
                    let measured = self.scan.tally.measuredKilobytes(of: family) != nil
                    Button {
                        self.overview.pick(family)
                    } label: {
                        HStack(spacing: 10) {
                            RoundedRectangle(cornerRadius: 3).fill(Palette.color(family)).frame(width: 10, height: 10)
                            // Never cut: with no room for a line, a name takes two.
                            Text(family.name)
                                .fontWeight(.medium)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if self.width >= 246 {
                                let share = self.scan.tally.reclaimableKilobytes > 0 && measured
                                    ? "\(Int((Double(kilobytes) / total * 100).rounded()))%"
                                    : ""
                                Text(share)
                                    .font(.callout)
                                    .foregroundStyle(.muted)
                                    .inPlaceAtOnce(as: share)
                                    .frame(width: 44, alignment: .trailing)
                            }
                            Text(measured ? SizeText.of(kilobytes: kilobytes) : "–")
                                .fontWeight(.semibold)
                                .lineLimit(1)
                                .inPlaceAtOnce(as: measured ? kilobytes : nil)
                                .frame(width: 64, alignment: .trailing)
                        }
                        .monospacedDigit()
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(self.overview.family == family ? .isSelected : [])
                }
            }
        }
        .animation(Motion.animation(.easeInOut(duration: 0.4)), value: self.scan.tally.reclaimableKilobytes)
    }
}
