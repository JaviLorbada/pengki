import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// What a bite draws from one frame to the next, in a ring as small as the menu bar panel's.
@MainActor
@Suite("Ring bite view")
struct RingBiteViewTests {
    private let size = 132.0
    private let bite = RingBite(item: .derivedData, start: 0, end: 0.5, eaten: 2)

    /// The pixels the ring covers at `now`, with `bites` long gone in and
    /// another that goes in at 0.
    private func covered(at now: TimeInterval, after bites: Int) throws -> Int {
        let bite = self.bite
        let view = RingBiteView(
            bite: bite,
            color: .blue,
            alpha: 1,
            innerRatio: 0.8,
            gap: 2,
            scale: 0.42,
            margin: 16,
            ringWasThere: true,
            bites: RingBitesViewModel(
                trackpad: FakeTrackpad(),
                crunch: FakeCrunch(),
                preferences: Preferences(storage: InMemoryPreferencesStore()),
            ),
        )
        let chews = BiteChews(alreadyIn: bites).taking(bites + 1, at: 0)
        let drawing = Canvas { context, size in
            let room = CGRect(origin: .zero, size: size)
            view.draw(chews, at: now, in: &context, ring: room.insetBy(dx: 16, dy: 16), room: room)
        }
        .frame(width: self.size, height: self.size)
        // On a ground too faint to count, as a picture of nothing can be another test's.
        .background(.black.opacity(0.02))
        let renderer = ImageRenderer(content: drawing)
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        let bitmap = NSBitmapImageRep(cgImage: image)
        let points = (0..<image.width).flatMap { x in (0..<image.height).map { (x, $0) } }
        return points.count { (bitmap.colorAt(x: $0.0, y: $0.1)?.alphaComponent ?? 0) > 0.5 }
    }

    @Test
    func `a chunk covers as much as it did in the ring on the frame that tears it off`() throws {
        // The first, and the last, which takes all that is left.
        for bites in [0, self.bite.count(innerRatio: 0.8) - 1] {
            let before = try self.covered(at: -1, after: bites)
            let torn = try self.covered(at: 0, after: bites)
            #expect(before > 0)
            #expect(abs(torn - before) <= before / 50, "after \(bites) bites")
        }
    }
}
