import SwiftUI

/// Bites going in, for the ring and the blocks alike: when each does
/// (`BiteChews`), in one Canvas that only redraws while something moves,
/// and what each is felt and heard as.
struct ChewingView: View {
    /// The bites the clean has got to.
    let taken: Int
    /// Room around the chart for the chunks to fly and the crumbs to fall in.
    let margin: Double
    private let bites: RingBitesViewModel
    private let draw: (BiteChews, TimeInterval, inout GraphicsContext, _ chart: CGRect, _ room: CGRect) -> Void
    @Environment(\.appearsActive) private var isInFront
    @Environment(\.stillness) private var stillness
    @State private var chews: BiteChews
    @State private var isMoving = false

    /// - Parameters:
    ///   - chews: the bites already in as it comes on screen, which don't move.
    ///   - bites: told of each bite as it goes in.
    ///   - draw: draws a moment of them in the chart's rectangle, with the room around it.
    init(
        taken: Int,
        chews: BiteChews,
        margin: Double = 56,
        bites: RingBitesViewModel,
        draw: @escaping (BiteChews, TimeInterval, inout GraphicsContext, _ chart: CGRect, _ room: CGRect) -> Void,
    ) {
        self.taken = taken
        self.margin = margin
        self.bites = bites
        self.draw = draw
        self._chews = State(initialValue: chews)
    }

    var body: some View {
        TimelineView(.animation(paused: !self.isMoving)) { timeline in
            let now = self.chews.drawing(at: timeline.date.timeIntervalSinceReferenceDate, isMoving: self.isMoving)
            Canvas { context, size in
                let room = CGRect(origin: .zero, size: size)
                let chart = room.insetBy(dx: self.margin, dy: self.margin)
                self.draw(self.chews, now, &context, chart, room)
            }
            // As the frame that shows the bite is drawn, so what is felt can't drift from what is seen.
            .onChange(of: self.chews.done(at: now)) { before, done in
                if done > before, !self.stillness.isStill {
                    self.bites.wentIn(at: now, isInFront: self.isInFront)
                }
            }
        }
        .padding(-self.margin)
        // Also true before the first of them has gone in.
        .preference(key: BitesMoveKey.self, value: self.isMoving || self.taken > self.chews.times.count)
        .onChange(of: self.taken, initial: true) { _, taken in
            let now = Date.now.timeIntervalSinceReferenceDate
            let chews = self.stillness.isStill ? BiteChews(alreadyIn: taken) : self.chews.taking(taken, at: now)
            self.chews = chews
            // Fewer, when a part couldn't go, moves nothing, and nothing would stop it.
            self.isMoving = chews.isMoving(at: now)
        }
        .task(id: self.chews.settled) {
            try? await Task.sleep(for: .seconds(max(0, self.chews.settled - Date.now.timeIntervalSinceReferenceDate)))
            if !Task.isCancelled, self.chews.settled <= Date.now.timeIntervalSinceReferenceDate {
                self.isMoving = false
            }
        }
    }
}
