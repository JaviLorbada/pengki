import Charts
import PengkiKit
import SwiftUI

/// The chart's bars, its lines and their amounts, both axes in points: the
/// layout has worked out where everything goes.
struct CleanedBarsView: View {
    let layout: CleanedChartLayout
    /// The lines' width, which the bars share.
    let width: CGFloat
    let amountsWidth: CGFloat
    let pointed: Int?
    let contrast: ChartContrast

    var body: some View {
        let height = Double(self.layout.height)
        Chart(self.layout.pieces) { piece in
            BarMark(
                x: .value("Bar", Double(self.layout.middle(of: piece.bar, in: self.width))),
                yStart: .value("Bottom", Double(piece.bottom)),
                yEnd: .value("Top", Double(piece.top)),
                width: .fixed(self.layout.barWidth(in: self.width)),
            )
            .foregroundStyle(Palette.color(piece.family))
            .cornerRadius(0)
            .clipShape(UnevenRoundedRectangle(
                topLeadingRadius: piece.isLast ? 4 : 0,
                topTrailingRadius: piece.isLast ? 4 : 0,
            ))
            .opacity(self.pointed == nil || self.pointed == piece.bar ? 1 : self.contrast.notPointedAt)
        }
        .chartXScale(domain: 0...Double(self.width))
        .chartYScale(domain: 0...height)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .trailing, values: [0, height / 2, height]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                    .foregroundStyle(value.index == 0 ? self.contrast.baseLine : self.contrast.line)
                // The amounts go from the top, and the base line has none.
                if value.index > 0, let amounts = self.layout.scale?.amounts {
                    AxisValueLabel(horizontalSpacing: 0) {
                        Text(amounts[2 - value.index])
                            .font(.callout)
                            .foregroundStyle(.muted)
                            .frame(width: self.amountsWidth, alignment: .trailing)
                    }
                }
            }
        }
        .chartPlotStyle { $0.frame(width: self.width, height: height) }
        .frame(width: self.width + self.amountsWidth, height: height, alignment: .topLeading)
    }
}
