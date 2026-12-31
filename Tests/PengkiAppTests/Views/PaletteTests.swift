import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

@Suite("Colors")
struct PaletteTests {
    /// The relative luminance of a color, as WCAG defines it.
    private func luminance(_ color: NSColor) -> Double {
        let color = color.usingColorSpace(.sRGB) ?? color
        func linear(_ value: CGFloat) -> Double {
            value <= 0.040_45 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.redComponent) + 0.7152 * linear(color.greenComponent)
            + 0.0722 * linear(color.blueComponent)
    }

    @Test
    func `a white label reads at 4.5 to 1 or more on the main buttons, on the system blue`() {
        // The system blue in each appearance, the accent most people keep.
        let light = Palette.darkened(NSColor(rgb: 0x007AFF), dark: false)
        let dark = Palette.darkened(NSColor(rgb: 0x0A84FF), dark: true)
        for fill in [light, dark] {
            #expect(1.05 / (self.luminance(fill) + 0.05) >= 4.5)
        }
    }

    @Test(arguments: [
        NSAppearance.Name.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua,
    ])
    func `a white label reads at 4.5 to 1 or more on the red of what is gone for good`(name: NSAppearance.Name) {
        var fill: NSColor?
        NSAppearance(named: name)?.performAsCurrentDrawingAppearance {
            fill = NSColor(Palette.goneForGood).usingColorSpace(.sRGB)
        }
        let ratio = fill.map { self.contrast($0, NSColor(rgb: 0xFFFFFF)) } ?? 0
        #expect(ratio >= 4.5, "\(ratio):1")
    }
}

extension PaletteTests {
    /// The surfaces muted text sits on: the panel, and a card's fill over
    /// it, as the system draws that fill in the appearance.
    private func surfaces(dark: Bool, increasedContrast: Bool) -> [NSColor] {
        let panel = NSColor(rgb: dark ? 0x262628 : 0xF9F9FA)
        let name: NSAppearance.Name = switch (dark, increasedContrast) {
        case (false, false):
            .aqua
        case (true, false):
            .darkAqua
        case (false, true):
            .accessibilityHighContrastAqua
        case (true, true):
            .accessibilityHighContrastDarkAqua
        }
        var fill = NSColor.quinarySystemFill
        NSAppearance(named: name)?.performAsCurrentDrawingAppearance {
            fill = NSColor.quinarySystemFill.usingColorSpace(.sRGB) ?? fill
        }
        let card = panel.blended(withFraction: fill.alphaComponent, of: fill.withAlphaComponent(1)) ?? panel
        return [panel, card]
    }

    private func contrast(_ one: NSColor, _ other: NSColor) -> Double {
        let a = self.luminance(one)
        let b = self.luminance(other)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    @Test
    func `muted text reads at 4.5 to 1 or more on the panels and cards, and 7 to 1 with Increase Contrast`() {
        for dark in [false, true] {
            for increased in [false, true] {
                let muted = NSColor(rgb: MutedStyle.rgb(dark: dark, increasedContrast: increased))
                for surface in self.surfaces(dark: dark, increasedContrast: increased) {
                    let ratio = self.contrast(muted, surface)
                    #expect(ratio >= (increased ? 7 : 4.5), "dark \(dark), increased \(increased): \(ratio):1")
                }
            }
        }
        // Without Increase Contrast it is the gray it was.
        #expect(MutedStyle.rgb(dark: false, increasedContrast: false) == 0x636368)
        #expect(MutedStyle.rgb(dark: true, increasedContrast: false) == 0x9A9AA0)
    }

    @Test
    func `muted text reads at 4.5 to 1 or more on an opened line's gray, and 7 to 1 with Increase Contrast`() {
        for dark in [false, true] {
            // The system's gray under a selected row in a window behind.
            let gray = NSColor(rgb: dark ? 0x464646 : 0xDCDCDC)
            for increased in [false, true] {
                let muted = NSColor(rgb: MutedStyle.rgb(dark: dark, increasedContrast: increased, onOpenedLine: true))
                let ratio = self.contrast(muted, gray)
                #expect(ratio >= (increased ? 7 : 4.5), "dark \(dark), increased \(increased): \(ratio):1")
            }
        }
    }

    @Test
    func `every item's color stands 2 to 1 or more from the card its palette was made for, light and dark`() {
        let white = NSColor(rgb: 0xFFFFFF)
        let darkCard = NSColor(rgb: 0x27272B)
        for item in Item.allCases {
            let hex = Palette.hex(item)
            let light = self.contrast(NSColor(rgb: hex.light), white)
            let dark = self.contrast(NSColor(rgb: hex.dark), darkCard)
            #expect(light >= 2, "\(item.rawValue), light: \(light):1")
            #expect(dark >= 2, "\(item.rawValue), dark: \(dark):1")
        }
    }

    @Test
    func `with Increase Contrast a block's edge stands 3 to 1 from the card in its own hue, light and dark`() {
        for item in Item.allCases {
            for dark in [false, true] {
                let edge = Palette.edge(item, dark: dark)
                for surface in self.surfaces(dark: dark, increasedContrast: true) {
                    let ratio = self.contrast(edge, surface)
                    #expect(ratio >= 3, "\(item.rawValue), dark \(dark): \(ratio):1")
                }
            }
        }
    }
}

/// On the main actor: resolving AppKit's colors off it, from several tests at
/// once, can wait on the main thread for good.
@MainActor
extension PaletteTests {
    /// A status's or an accent's badge in one appearance, on one surface.
    private struct Badge {
        let environment: EnvironmentValues
        let colors: BadgeColors

        init(_ color: Color, dark: Bool, increasedContrast: Bool, onSelection: Bool = false) {
            var environment = EnvironmentValues()
            environment.colorScheme = dark ? .dark : .light
            // The contrast itself only reads: this is what sets it.
            environment._colorSchemeContrast = increasedContrast ? .increased : .standard
            self.environment = environment
            self.colors = BadgeColors(
                color,
                scheme: environment.colorScheme,
                contrast: environment.colorSchemeContrast,
                onSelection: onSelection,
            )
        }

        var text: NSColor {
            NSColor(cgColor: self.colors.text.resolve(in: self.environment).cgColor) ?? .clear
        }

        var edge: NSColor? {
            self.colors.edge.flatMap { NSColor(cgColor: $0.resolve(in: self.environment).cgColor) }
        }

        /// Its tint over the surface it sits on, laid in sRGB, as it is drawn;
        /// `blended` mixes in calibrated RGB, some 0.3:1 off.
        func fill(on surface: NSColor) -> NSColor {
            let surface = surface.usingColorSpace(.sRGB) ?? surface
            let fill = self.colors.fill.resolve(in: self.environment)
            let tint = CGFloat(fill.opacity)
            return NSColor(
                srgbRed: surface.redComponent * (1 - tint) + CGFloat(fill.red) * tint,
                green: surface.greenComponent * (1 - tint) + CGFloat(fill.green) * tint,
                blue: surface.blueComponent * (1 - tint) + CGFloat(fill.blue) * tint,
                alpha: 1,
            )
        }
    }

    /// Every color a badge can take: the statuses that have one, and the
    /// accents to choose from in System Settings, which `active` follows. In
    /// the app the blue one is AppKit's, darker than SwiftUI's blue.
    private var badgeColors: [Color] {
        StatusColor.allCases.filter(\.hasBadge).map(\.color)
            + [.blue, .purple, .pink, .red, .orange, .yellow, .green, .gray]
            + [Color(light: 0x007AFF, dark: 0x007AFF)]
    }

    @Test
    func `a badge's words read at 4.5 to 1 or more on the panels and cards, and 7 to 1 with Increase Contrast`() {
        for color in self.badgeColors {
            for dark in [false, true] {
                for increased in [false, true] {
                    let badge = Badge(color, dark: dark, increasedContrast: increased)
                    for surface in self.surfaces(dark: dark, increasedContrast: increased) {
                        let ratio = self.contrast(badge.text, badge.fill(on: surface))
                        #expect(
                            ratio >= (increased ? 7 : 4.5),
                            "\(color), dark \(dark), increased \(increased): \(ratio):1",
                        )
                    }
                }
            }
        }
    }

    @Test
    func `a badge's words read at 4.5 to 1 or more on a selected row, in the window in front or behind`() {
        for dark in [false, true] {
            // The system's selection, blue in front and gray behind, where
            // the badge keeps its color.
            let front = NSColor(rgb: dark ? 0x0059D1 : 0x0064E1)
            let behind = NSColor(rgb: dark ? 0x464646 : 0xDCDCDC)
            for increased in [false, true] {
                for status in [StatusColor.active, .flagged] {
                    let blue = Badge(status.color, dark: dark, increasedContrast: increased, onSelection: true)
                    let gray = Badge(status.color, dark: dark, increasedContrast: increased)
                    let inFront = self.contrast(blue.text, blue.fill(on: front))
                    let isBehind = self.contrast(gray.text, gray.fill(on: behind))
                    let badge = "\(status), dark \(dark), increased \(increased)"
                    #expect(inFront >= (increased ? 7 : 4.5), "\(badge), in front: \(inFront):1")
                    #expect(isBehind >= 4.5, "\(badge), behind: \(isBehind):1")
                }
            }
        }
    }

    /// A status's words outside a badge, as they are drawn in one appearance.
    private func words(_ status: StatusColor, dark: Bool, increased: Bool, onSelection: Bool = false) -> NSColor {
        var environment = EnvironmentValues()
        environment.colorScheme = dark ? .dark : .light
        environment._colorSchemeContrast = increased ? .increased : .standard
        environment.backgroundProminence = onSelection ? .increased : .standard
        let color = status.words.resolve(in: environment).resolve(in: environment)
        return NSColor(cgColor: color.cgColor) ?? .clear
    }

    @Test(arguments: [StatusColor.flagged, .done])
    func `a status's words read at 4.5 to 1 or more without a badge, and 7 to 1 with Increase Contrast`(
        status: StatusColor,
    ) {
        for dark in [false, true] {
            // A sheet and Settings are close to the panel; white is the most
            // a light one can be.
            let sheet = NSColor(rgb: dark ? 0x323232 : 0xFFFFFF)
            for increased in [false, true] {
                let words = self.words(status, dark: dark, increased: increased)
                for surface in self.surfaces(dark: dark, increasedContrast: increased) + [sheet] {
                    let ratio = self.contrast(words, surface)
                    #expect(ratio >= (increased ? 7 : 4.5), "dark \(dark), increased \(increased): \(ratio):1")
                }
            }
        }
    }

    @Test
    func `"In Trash" reads at 4.5 to 1 or more on a selected row, in the window in front or behind`() {
        for dark in [false, true] {
            // The system's selection, blue in front and gray behind.
            let front = NSColor(rgb: dark ? 0x0059D1 : 0x0064E1)
            let behind = NSColor(rgb: dark ? 0x464646 : 0xDCDCDC)
            let inFront = self.contrast(self.words(.done, dark: dark, increased: false, onSelection: true), front)
            let isBehind = self.contrast(self.words(.done, dark: dark, increased: false), behind)
            #expect(inFront >= 4.5, "dark \(dark), in front: \(inFront):1")
            #expect(isBehind >= 4.5, "dark \(dark), behind: \(isBehind):1")
        }
    }

    @Test
    func `in the dark a status's words are its own color`() {
        var environment = EnvironmentValues()
        environment.colorScheme = .dark
        for status in [StatusColor.flagged, .done] {
            #expect(status.words.resolve(in: environment) == status.color)
        }
    }

    @Test
    func `with Increase Contrast a badge takes an edge that stands 3 to 1 from the card, and none without`() throws {
        for color in self.badgeColors {
            for dark in [false, true] {
                #expect(Badge(color, dark: dark, increasedContrast: false).edge == nil)
                let edge = try #require(Badge(color, dark: dark, increasedContrast: true).edge)
                for surface in self.surfaces(dark: dark, increasedContrast: true) {
                    let ratio = self.contrast(edge, surface)
                    #expect(ratio >= 3, "\(color), dark \(dark): \(ratio):1")
                }
            }
        }
    }
}
