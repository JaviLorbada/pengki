import SwiftUI

/// A bar for each day or week, its caches one on the other, between a base
/// line and two lines with their amounts. Pointing at a bar, or walking to it
/// with the arrow keys, dims the others, and the numbers around the chart say
/// the rest: nothing floats over it.
struct CleanedChartView: View {
    @Environment(CleanedViewModel.self) private var model
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @FocusState private var isFocused: Bool
    /// VoiceOver's place among the bars, which follows the arrow keys.
    @AccessibilityFocusState private var spoken: Int?
    let summary: CleanedSummary

    /// The room at the trailing side for the amounts.
    private let amountsWidth: CGFloat = 48
    /// The labels' line under the base line, and the gap over it.
    private let labelsHeight: CGFloat = 15
    private let labelsGap: CGFloat = 8

    var body: some View {
        let layout = CleanedChartLayout(self.summary.bars)
        GeometryReader { proxy in
            let width = max(proxy.size.width - self.amountsWidth, 1)
            VStack(alignment: .leading, spacing: self.labelsGap) {
                CleanedBarsView(
                    layout: layout,
                    width: width,
                    amountsWidth: self.amountsWidth,
                    pointed: self.model.pointed,
                    contrast: ChartContrast(self.colorSchemeContrast),
                )
                self.labels(layout, width: width)
            }
            .accessibilityHidden(true)
            .overlay(alignment: .topLeading) {
                self.columns(layout, width: width)
            }
        }
        .frame(height: layout.height + self.labelsGap + self.labelsHeight)
    }

    private func labels(_ layout: CleanedChartLayout, width: CGFloat) -> some View {
        let labelled = self.summary.bars.enumerated().filter { $0.element.label != nil }
        // A day's label sits under its bar, and a month's starts with its week.
        let isDay = self.summary.bars.last?.days.count == 1
        let toEdge = isDay ? 0 : layout.barWidth(in: width) / 2
        return CleanedLabelsLayout(
            anchors: labelled.map { layout.middle(of: $0.offset, in: width) - toEdge },
            isCentered: isDay,
        ) {
            ForEach(labelled, id: \.offset) { index, bar in
                Text(bar.label ?? "")
                    .foregroundStyle(index == self.model.pointed ? AnyShapeStyle(.primary) : AnyShapeStyle(.muted))
                    // Nobody knows of the days before the record began.
                    .opacity(bar.caches == nil ? 0.5 : 1)
            }
        }
        .font(.callout)
        .frame(width: width, height: self.labelsHeight)
    }

    /// The bars for the pointer, the keyboard and VoiceOver: a clear view, as
    /// the chart has an element for each piece, and none for a day without.
    private func columns(_ layout: CleanedChartLayout, width: CGFloat) -> some View {
        ZStack {
            ForEach(Array(self.summary.bars.enumerated()), id: \.offset) { index, bar in
                Color.clear
                    .frame(width: layout.barWidth(in: width), height: layout.height)
                    .accessibilityElement()
                    .accessibilityLabel("\(bar.dates), \(self.summary.figures(of: bar).spoken)")
                    .accessibilityFocused(self.$spoken, equals: index)
                    .position(x: layout.middle(of: index, in: width), y: layout.height / 2)
            }
        }
        .frame(width: width)
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case let .active(location):
                self.model.point(at: layout.bar(at: location.x, in: width))
            case .ended:
                self.model.point(at: nil)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Cleaned, \(self.summary.whole.dates)")
        .focusable()
        // The bar in full color among the dimmed ones shows the focus.
        .focusEffectDisabled()
        .focused(self.$isFocused)
        .onChange(of: self.isFocused) {
            self.isFocused ? self.model.walk(by: 0) : self.model.point(at: nil)
        }
        .onKeyPress(keys: [.leftArrow, .rightArrow]) { press in
            guard press.modifiers.isDisjoint(with: [.shift, .control, .option, .command]) else {
                return .ignored
            }

            self.model.walk(by: press.key == .leftArrow ? -1 : 1)
            self.spoken = self.model.pointed
            return .handled
        }
    }
}
