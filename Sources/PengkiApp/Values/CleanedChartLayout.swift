import CoreGraphics

/// Where the Cleaned screen's chart draws its bars, in points.
struct CleanedChartLayout {
    /// From the base line to the top one.
    let height: CGFloat = 190
    /// The amounts on the lines; nil with nothing to measure.
    let scale: CleanedScale?
    /// From the oldest bar, each from the base line up.
    let pieces: [CleanedPiece]
    private let count: Int

    init(_ bars: [CleanedBar]) {
        let tallest = bars.compactMap(\.sum?.kilobytes).max() ?? 0
        let scale = CleanedScale(holding: tallest * 1024)
        let pointsPerKilobyte = self.height * 1024 / CGFloat(scale.top)
        self.count = bars.count
        self.scale = tallest > 0 ? scale : nil
        self.pieces = bars.enumerated().flatMap { index, bar in
            CleanedStack(bar.caches ?? [:], bar: index, pointsPerKilobyte: pointsPerKilobyte).pieces
        }
    }

    /// How wide a bar is in a chart `width` wide.
    func barWidth(in width: CGFloat) -> CGFloat {
        min(28, 0.62 * width / CGFloat(max(self.count, 1)))
    }

    /// The middle of a bar. The first bar starts where the lines do, and the
    /// last ends with them.
    func middle(of bar: Int, in width: CGFloat) -> CGFloat {
        let barWidth = self.barWidth(in: width)
        return barWidth / 2 + CGFloat(bar) * (width - barWidth) / CGFloat(max(self.count - 1, 1))
    }

    /// The bar nearest to `x`, so none is too thin to point at.
    func bar(at x: CGFloat, in width: CGFloat) -> Int? {
        (0..<self.count).min { abs(self.middle(of: $0, in: width) - x) < abs(self.middle(of: $1, in: width) - x) }
    }
}
