import SwiftUI
import Testing
@testable import PengkiApp

/// The colors a row's dot and bar and an inspector's dot are drawn in, read
/// from their pictures.
@MainActor
struct DrawnColors {
    private let app: AppCoordinator

    init(app: AppCoordinator) {
        self.app = app
    }

    /// The first mark across the row's middle, its dot, and the longest, its
    /// bar. A mark is thinner than a button: 6 points above and below it is
    /// the row again.
    func row(_ row: some View) throws -> (dot: NSColor, bar: NSColor) {
        let image = try self.image(of: row, height: 40)
        let scale = image.pixelsWide / Int(image.size.width)
        let middle = image.pixelsHigh / 2
        let marks = (0..<image.pixelsWide).split { x in
            let color = image.colorAt(x: x, y: middle)
            return [-6, 6].contains { image.colorAt(x: x, y: middle + $0 * scale) == color }
        }
        let dot = try #require(marks.first)
        let bar = try #require(marks.max { $0.count < $1.count })
        try #require(bar.count > 90 * scale)
        return try (
            #require(image.colorAt(x: (dot.startIndex + dot.endIndex) / 2, y: middle)),
            #require(image.colorAt(x: (bar.startIndex + bar.endIndex) / 2, y: middle)),
        )
    }

    /// The dot at the top of an inspector, 8 points wide.
    func inspector(_ details: some View) throws -> NSColor {
        let image = try self.image(of: details, height: 700)
        let scale = CGFloat(image.pixelsWide) / image.size.width
        return try #require(image.colorAt(x: Int(22 * scale), y: Int(WindowLayout.topRowLine * scale)))
    }

    private func image(of view: some View, height: CGFloat) throws -> NSBitmapImageRep {
        let drawn = DrawnView(
            view.environment(models: self.app)
                .environment(\.extrasColumns, .full)
                .frame(maxHeight: .infinity, alignment: .top),
            width: 900,
            height: height,
        )
        return try #require(NSBitmapImageRep(data: drawn.picture()))
    }
}
