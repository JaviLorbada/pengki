import PengkiKit
import SwiftUI

/// Each cache cleaned in the period and how much of it went, which also says
/// what the chart's colors are: four in a row from 560 points, two below.
struct CleanedCachesView: View {
    let caches: [CleanedCache]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            self.grid(columns: 4).frame(minWidth: 560)
            self.grid(columns: 2)
        }
    }

    private func grid(columns: Int) -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .topLeading), count: columns),
            alignment: .leading,
            spacing: 16,
        ) {
            ForEach(self.caches) { cache in
                CleanedCacheView(cache: cache)
            }
        }
    }
}

private struct CleanedCacheView: View {
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    let cache: CleanedCache

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Palette.color(self.cache.family))
                    .frame(width: 11, height: 11)
                    .opacity(self.cache.size == nil ? ChartContrast(self.colorSchemeContrast).notPointedAt : 1)
                Text(self.cache.family.name)
                    .font(.callout)
                    .foregroundStyle(.muted)
                    // A long name takes two lines: it is never cut.
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(self.cache.size ?? "–")
                .font(.title3.weight(.semibold))
                .foregroundStyle(self.cache.size == nil ? AnyShapeStyle(.muted) : AnyShapeStyle(.primary))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(self.cache.family.name), \(self.cache.size ?? "nothing")")
    }
}
