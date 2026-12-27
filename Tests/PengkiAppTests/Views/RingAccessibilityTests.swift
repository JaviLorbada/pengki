import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat
import PengkiKit
import Testing
@testable import PengkiApp

/// What VoiceOver finds in the overview's ring: one group, holding each
/// family, then its items, as buttons.
@MainActor
@Suite("Ring accessibility")
struct RingAccessibilityTests {
    private let fake = FakeApp()

    /// The overview's center, measured, with DerivedData selected.
    private func ring() throws -> (AppCoordinator, AccessibilityElement) {
        let app = self.fake.app()
        app.showResults(sampleResults)
        let tree = AccessibilityTree(OverviewContentView().environment(models: app), width: 900, height: 1100)
        let ring = try #require(tree.all.first { $0.label.hasPrefix("Reclaimable space") })
        return (app, ring)
    }

    @Test
    func `the ring is one group that says the reclaimable space with its size`() throws {
        let (app, ring) = try self.ring()
        #expect(ring.role == "AXGroup")
        #expect(ring.label == "Reclaimable space, \(SizeText.of(kilobytes: app.scan.tally.reclaimableKilobytes))")
    }

    @Test
    func `the ring reads each family, then its items, with their sizes`() throws {
        let (app, ring) = try self.ring()
        let tally = app.scan.tally
        let read = Family.allCases.flatMap { family in
            let size = tally.measuredKilobytes(of: family).map { SizeText.of(kilobytes: $0) } ?? "not measured"
            let items = family.items.compactMap { app.scan.rows[$0] }.map {
                "\($0.item.name), \(SizeText.of(kilobytes: $0.shownKilobytes))"
            }
            return ["\(family.name), \(size)"] + items
        }
        #expect(ring.children.map(\.label) == read)
        #expect(ring.children.allSatisfy { $0.role == "AXButton" })
        let selected = try #require(app.overview.selection)
        #expect(ring.children.filter(\.isSelected).map(\.label) == read.filter { $0.hasPrefix("\(selected.name),") })
    }

    @Test
    func `pressing an item selects it, and pressing a family opens its cache and says it is selected`() throws {
        let (app, ring) = try self.ring()
        let swiftPM = try #require(ring.children.first { $0.label.hasPrefix("\(Item.swiftpmCache.name),") })
        swiftPM.press()
        #expect(app.overview.selection == .swiftpmCache)

        let homebrew = try #require(ring.children.first { $0.label.hasPrefix("\(Family.homebrew.name),") })
        homebrew.press()
        #expect(app.window.screen == .cache(.homebrew))
        #expect(app.overview.selection == .homebrew)
        let tree = AccessibilityTree(OverviewContentView().environment(models: app), width: 900, height: 1100)
        let again = try #require(tree.all.first { $0.label.hasPrefix("Reclaimable space") })
        let selected = again.children.filter(\.isSelected).map(\.label)
        #expect(selected.count == 2, "the family and its one item")
        #expect(selected.allSatisfy { $0.hasPrefix("Homebrew") })
    }
}
