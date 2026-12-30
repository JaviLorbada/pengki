import SwiftUI
import Testing
@testable import PengkiApp

/// The picker between Ring and Blocks as drawn, in words and in symbols. Off
/// the screen the glass is a thin white veil, whatever its tint, which takes a
/// little from the fill: 1.27:1 on screen is 1.23:1 here.
@MainActor
@Suite("Chart picker")
struct ChartStylePickerViewTests {
    /// How light the picker is at `x` points into Ring, at half its height.
    private func luminance(
        x: CGFloat,
        chosen: WindowViewModel.ChartStyle,
        showsText: Bool,
        scheme: ColorScheme = .light,
        contrast: ColorSchemeContrast = .standard,
    ) throws -> Double {
        let picker = ChartStylePickerView(selection: .constant(chosen), showsText: showsText)
            .fixedSize()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.panel)
            .environment(\.colorScheme, scheme)
            .environment(\._colorSchemeContrast, contrast)
        let height = CenterHeaderView.controlHeight
        let drawn = DrawnView(picker, width: 200, height: height)
        let image = try #require(NSBitmapImageRep(data: drawn.picture()))
        let scale = CGFloat(image.pixelsWide) / 200
        return image.luminance(atPoint: CGPoint(x: x, y: height / 2), scale: scale)
    }

    private func contrast(_ one: Double, _ other: Double) -> Double {
        (max(one, other) + 0.05) / (min(one, other) + 0.05)
    }

    @Test(arguments: [true, false])
    func `in light the chosen segment is drawn darker than the track, in words and in symbols`(showsText: Bool) throws {
        // Inside the capsule, before the word or the symbol starts.
        let chosen = try self.luminance(x: 5, chosen: .ring, showsText: showsText)
        let track = try self.luminance(x: 5, chosen: .blocks, showsText: showsText)
        #expect(chosen < track)
        let ratio = self.contrast(chosen, track)
        #expect(ratio >= 1.2, "\(ratio):1")
    }

    @Test(arguments: [ColorScheme.light, .dark], [true, false])
    func `with Increase Contrast the chosen segment has an edge, 3 to 1 or more`(
        scheme: ColorScheme,
        showsText: Bool,
    ) throws {
        func luminance(x: CGFloat, chosen: WindowViewModel.ChartStyle) throws -> Double {
            try self.luminance(x: x, chosen: chosen, showsText: showsText, scheme: scheme, contrast: .increased)
        }
        let edge = try luminance(x: 2.5, chosen: .ring)
        #expect(try self.contrast(edge, luminance(x: 2.5, chosen: .blocks)) >= 3, "from the track")
        #expect(try self.contrast(edge, luminance(x: 5, chosen: .ring)) >= 3, "from the capsule")
    }
}
