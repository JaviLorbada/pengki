import SwiftUI
import Testing
@testable import PengkiApp

/// The header's picker as drawn, with more than two choices: whichever is
/// chosen looks it, as Ring and Blocks do.
@MainActor
@Suite("Glass picker")
struct GlassPickerViewTests {
    private struct Choice: Hashable, Identifiable {
        let id: Int
    }

    /// How light the picker is at `x` points into a segment, at half its height.
    private func luminance(
        x: CGFloat,
        into segment: Int,
        chosen: Int,
        scheme: ColorScheme = .light,
        contrast: ColorSchemeContrast = .standard,
    ) throws -> Double {
        let picker = GlassPickerView(
            label: "Number",
            help: "",
            choices: (0..<3).map(Choice.init),
            name: { "\($0.id)" },
            selection: .constant(Choice(id: chosen)),
            segment: { _ in Color.clear.frame(width: 40) },
        )
        .fixedSize()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.panel)
        .environment(\.colorScheme, scheme)
        .environment(\._colorSchemeContrast, contrast)
        let height = CenterHeaderView.controlHeight
        let drawn = DrawnView(picker, width: 200, height: height)
        let image = try #require(NSBitmapImageRep(data: drawn.picture()))
        // The track starts 2 points before the first segment.
        let point = CGPoint(x: 2 + CGFloat(segment) * 40 + x, y: height / 2)
        return image.luminance(atPoint: point, scale: CGFloat(image.pixelsWide) / 200)
    }

    private func contrast(_ one: Double, _ other: Double) -> Double {
        (max(one, other) + 0.05) / (min(one, other) + 0.05)
    }

    @Test(arguments: 0..<3)
    func `in light each choice is drawn darker than the track once chosen`(segment: Int) throws {
        let chosen = try self.luminance(x: 20, into: segment, chosen: segment)
        let track = try self.luminance(x: 20, into: segment, chosen: (segment + 1) % 3)
        #expect(chosen < track)
        #expect(self.contrast(chosen, track) >= 1.2)
    }

    @Test(arguments: 0..<3, [ColorScheme.light, .dark])
    func `with Increase Contrast each choice has an edge once chosen, 3 to 1 or more`(
        segment: Int,
        scheme: ColorScheme,
    ) throws {
        func luminance(x: CGFloat, chosen: Int) throws -> Double {
            try self.luminance(x: x, into: segment, chosen: chosen, scheme: scheme, contrast: .increased)
        }
        let edge = try luminance(x: 0.5, chosen: segment)
        #expect(try self.contrast(edge, luminance(x: 0.5, chosen: (segment + 1) % 3)) >= 3, "from the track")
        #expect(try self.contrast(edge, luminance(x: 20, chosen: segment)) >= 3, "from the capsule")
    }
}
