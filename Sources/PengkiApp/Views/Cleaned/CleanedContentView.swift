import SwiftUI

/// The number, the chart it adds up and its caches, on one leading edge. While
/// a bar is pointed at, the number and the caches are that bar's.
struct CleanedContentView: View {
    @Environment(CleanedViewModel.self) private var model

    var body: some View {
        if let summary = self.model.summary {
            let figures = summary.figures(of: self.model.pointed.map { summary.bars[$0] })
            VStack(alignment: .leading, spacing: 24) {
                CleanedNumberView(figures: figures, whole: summary.figures())
                CleanedChartView(summary: summary)
                CleanedCachesView(caches: figures.caches)
            }
            .padding(.horizontal, CenterHeaderView.horizontalPadding)
            .padding(.top, 20)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
