import PengkiKit
import SwiftUI

/// The menu bar panel's ring: how much the panel can reclaim, with
/// what is ticked in full color. The rows beside it are its legend. A clean takes
/// the window's bites out of it, drawn smaller, as the ring is.
struct PanelRingView: View {
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    let caches: PanelCaches
    /// The clean that runs, or ran last.
    let cleanNumber: Int
    let meal: () -> RingMeal
    private let innerRatio = 0.8
    /// The last clean the ring has closed up after: it keeps the place of what
    /// a clean took until its last crumbs have fallen.
    @State private var closedAfter: Int?

    init(caches: PanelCaches, cleanNumber: Int, meal: @escaping () -> RingMeal) {
        self.caches = caches
        self.cleanNumber = cleanNumber
        self.meal = meal
        // A ring that comes on screen after a clean has nothing to wait for.
        self._closedAfter = State(initialValue: caches.tally.isCleaning ? nil : cleanNumber)
    }

    var body: some View {
        let contrast = ChartContrast(self.colorSchemeContrast)
        let isCleaning = self.caches.tally.isCleaning
        let isOpen = isCleaning || self.closedAfter != self.cleanNumber
        let slices = self.caches.slices(keepingCleaned: isOpen)
        let isEaten = slices.contains { $0.eaten > 0 }
        ZStack {
            RingView(
                segments: slices.flatMap { slice in
                    [
                        // Room for the bites, which closes up once they have settled.
                        RingView.Segment(id: "\(slice.family.name) eaten", weight: slice.eaten, color: .clear),
                        RingView.Segment(
                            id: slice.family.name,
                            weight: slice.share - slice.eaten,
                            color: Palette.color(slice.family).opacity(self.opacity(
                                of: slice.tone,
                                in: contrast,
                            )),
                        ),
                    ]
                },
                innerRatio: self.innerRatio,
                contrast: contrast,
                onSelect: { _ in },
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            // Handed over to the bites at once, as in the window's ring.
            .transaction { transaction in
                if isEaten {
                    transaction.animation = nil
                }
            }
            .overlay {
                RingBitesView(
                    contrast: contrast,
                    innerRatio: self.innerRatio,
                    // Under half the window's ring across, and up to the panel's edge.
                    scale: 0.42,
                    margin: 16,
                    closesAfter: 0,
                    look: { self.look(of: $0, in: slices, contrast) },
                    meal: {
                        let meal = self.meal()
                        return RingMeal(bites: meal.bites, isCleaning: isOpen, cleanNumber: meal.cleanNumber)
                    },
                )
            }
            // By the clean's number, as the ring may never draw a short one running.
            .backgroundPreferenceValue(BitesMoveKey.self) { moves in
                Color.clear.onChange(of: isCleaning || moves ? nil : self.cleanNumber) { _, settled in
                    self.closedAfter = settled ?? self.closedAfter
                }
            }
            .animation(isEaten ? nil : Motion.closing(after: 0), value: isEaten)
            .animation(Motion.animation(), value: slices.map(\.share))
            .animation(Motion.animation(.easeInOut(duration: 0.25)), value: slices.map(\.tone))
            if self.caches.hasNothingToClean {
                self.nothingToClean
            } else {
                self.total
            }
        }
        .frame(width: 100, height: 100)
    }

    private var total: some View {
        VStack(spacing: 0) {
            Text(SizeText.of(kilobytes: self.caches.reclaimableKilobytes))
                .font(.headline)
                .monospacedDigit()
            Text("reclaimable")
                .font(.caption)
                .foregroundStyle(.muted)
        }
        // The number changes at once, so it takes its new place at once too:
        // the clean's animation left it where the longer one began, to drift back.
        .transaction { transaction in
            transaction.animation = nil
        }
        .accessibilityElement(children: .combine)
    }

    /// In the words the window's blocks have for it, while the window has
    /// nothing either.
    private var nothingToClean: some View {
        VStack(spacing: 0) {
            Image(systemName: "checkmark")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(StatusColor.done.words)
                .padding(.bottom, 3)
            Text("Nothing")
                .font(.headline)
            Text(self.caches.windowMayHaveMore ? "to clean here" : "to clean")
                .font(.caption)
                .foregroundStyle(.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(self.caches.windowMayHaveMore ? "Nothing to clean here" : "Nothing to clean")
    }

    private func look(
        of item: Item,
        in slices: [PanelSlice],
        _ contrast: ChartContrast,
    ) -> (color: Color, alpha: Double) {
        let slice = slices.first { $0.family == item.family }
        return (color: Palette.color(item.family), alpha: slice.map { self.opacity(of: $0.tone, in: contrast) } ?? 1)
    }

    private func opacity(of tone: PanelSlice.Tone, in contrast: ChartContrast) -> Double {
        switch tone {
        case .ticked:
            1
        case .unticked:
            contrast.dimmed
        case .lastScan:
            contrast.lastScan
        }
    }
}
