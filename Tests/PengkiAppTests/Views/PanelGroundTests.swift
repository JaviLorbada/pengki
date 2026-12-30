import AppKit
import SwiftUI
import Testing
@testable import PengkiApp

@MainActor
@Suite("Menu bar panel's ground")
struct PanelGroundTests {
    /// The color macOS's glass takes under the panel, measured on macOS 27
    /// over a white window and over a black one.
    private func glass(dark: Bool) -> [UInt32] {
        dark ? [0x7A7A7A, 0x202020] : [0xFEFEFE, 0x888888]
    }

    /// Where the panel's gray texts are, in points.
    private func mutedText(height: CGFloat) -> [String: CGRect] {
        [
            "the free space": CGRect(x: 228, y: 14, width: 84, height: 20),
            "the ring's caption": CGRect(x: 36, y: 104, width: 62, height: 15),
            "the sizes": CGRect(x: 262, y: 42, width: 50, height: 104),
            // Up to Scan Now, which is a link.
            "the last scan": CGRect(x: 16, y: height - 206, width: 76, height: 16),
            "the note": CGRect(x: 16, y: height - 190, width: 200, height: 16),
            "the shortcuts": CGRect(x: 286, y: height - 80, width: 26, height: 64),
        ]
    }

    @Test(arguments: [false, true], [false, true])
    func `gray text on the panel reads over a white and a black window, and stays quieter than the rest`(
        dark: Bool,
        increasedContrast: Bool,
    ) async throws {
        let app = FakeApp().app()
        await app.scan.scanAndWait()
        for glass in self.glass(dark: dark) {
            let renderer = ImageRenderer(
                content: MenuBarPanelView()
                    .background(Color(nsColor: NSColor(rgb: glass)))
                    .environment(models: app)
                    .environment(\.colorScheme, dark ? .dark : .light)
                    .environment(\._colorSchemeContrast, increasedContrast ? .increased : .standard),
            )
            renderer.scale = 2
            let image = try NSBitmapImageRep(cgImage: #require(renderer.cgImage))
            let ground = image.luminance(atPoint: CGPoint(x: 4, y: 4), scale: 2)
            let name = image.strongestContrast(
                in: CGRect(x: 16, y: 14, width: 110, height: 24),
                scale: 2,
                on: ground,
            )
            for (text, rect) in self.mutedText(height: CGFloat(image.pixelsHigh) / 2) {
                let ratio = image.strongestContrast(in: rect, scale: 2, on: ground)
                let place = "\(text) on \(String(glass, radix: 16)), dark \(dark), increased \(increasedContrast)"
                #expect(ratio >= (increasedContrast ? 7 : 4.5), "\(place): \(ratio):1")
                #expect(name > ratio * 1.2, "\(place): \(ratio):1, the volume name \(name):1")
            }
        }
    }

    /// Where the caches' names are, past their dots, in points.
    private let cacheNames = CGRect(x: 160, y: 42, width: 60, height: 104)

    /// On a material, as macOS draws the panel, where the system's own styles
    /// turn vibrant.
    @Test(arguments: [false, true], [false, true])
    func `the caches' names are in the volume name's color`(dark: Bool, increasedContrast: Bool) async throws {
        let app = FakeApp().app()
        await app.scan.scanAndWait()
        let renderer = ImageRenderer(
            content: MenuBarPanelView()
                .background(.regularMaterial)
                .environment(models: app)
                .environment(\.colorScheme, dark ? .dark : .light)
                .environment(\._colorSchemeContrast, increasedContrast ? .increased : .standard),
        )
        renderer.scale = 2
        let image = try NSBitmapImageRep(cgImage: #require(renderer.cgImage))
        let ground = image.luminance(atPoint: CGPoint(x: 4, y: 4), scale: 2)
        let volume = image.strongestContrast(
            in: CGRect(x: 16, y: 14, width: 110, height: 24),
            scale: 2,
            on: ground,
        )
        let caches = image.strongestContrast(in: self.cacheNames, scale: 2, on: ground)
        #expect(abs(caches / volume - 1) < 0.05, "the caches \(caches):1, the volume \(volume):1")
    }
}
