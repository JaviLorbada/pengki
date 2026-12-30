import SwiftUI
import Testing
@testable import PengkiApp

/// A row of one of the lists, drawn, and where the things in it are, in
/// points from its leading edge.
@MainActor
struct DrawnRow {
    private let image: NSBitmapImageRep
    private let scale: CGFloat

    init(_ row: some View, in app: AppCoordinator, width: CGFloat, height: CGFloat = 40) throws {
        let columns = ExtrasColumns(width: width)
        let drawn = DrawnView(
            row.environment(models: app).environment(\.extrasColumns, columns),
            width: width,
            height: height,
        )
        self.image = try #require(NSBitmapImageRep(data: drawn.picture()))
        self.scale = CGFloat(self.image.pixelsWide) / width
    }

    /// The bar, track and all: the longest mark across the row's middle that
    /// is thinner than a button, so 6 points above and below it is the row again.
    func bar() throws -> ClosedRange<CGFloat> {
        let middle = self.image.pixelsHigh / 2
        let beside = Int(6 * self.scale)
        let marks = (0..<self.image.pixelsWide).split { x in
            let color = self.image.colorAt(x: x, y: middle)
            return [-beside, beside].contains { self.image.colorAt(x: x, y: middle + $0) == color }
        }
        let bar = try #require(marks.max { $0.count < $1.count })
        try #require(CGFloat(bar.count) > 90 * self.scale)
        return CGFloat(bar.startIndex) / self.scale...CGFloat(bar.endIndex) / self.scale
    }

    /// Where the last thing in the row ends.
    func end() throws -> CGFloat {
        let empty = self.image.colorAt(x: self.image.pixelsWide - 2, y: self.image.pixelsHigh / 2)
        let last = try #require((0..<self.image.pixelsWide - 2).last { x in
            (0..<self.image.pixelsHigh).contains { self.image.colorAt(x: x, y: $0) != empty }
        })
        return CGFloat(last + 1) / self.scale
    }
}
