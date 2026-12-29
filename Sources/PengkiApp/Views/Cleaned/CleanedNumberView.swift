import SwiftUI

/// The screen's one big number, its dates, and under them why it isn't surer.
struct CleanedNumberView: View {
    let figures: CleanedFigures
    /// The whole period's, whose lines keep their room while a bar has fewer,
    /// or the chart would move from under the pointer.
    let whole: CleanedFigures

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(self.figures.number)
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(self.figures.isNothing ? AnyShapeStyle(.muted) : AnyShapeStyle(.primary))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            ZStack(alignment: .topLeading) {
                self.lines(of: self.whole).hidden()
                self.lines(of: self.figures)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func lines(of figures: CleanedFigures) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach([figures.dates] + figures.notes, id: \.self) { line in
                Text(line)
            }
        }
        .font(.callout)
        .foregroundStyle(.muted)
    }
}
