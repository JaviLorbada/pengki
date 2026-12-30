import PengkiKit
import SwiftUI

/// The menu bar panel's ring: how much there is to reclaim, with what is
/// ticked in full color. The rows beside it are its legend.
struct PanelRingView: View {
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    let caches: PanelCaches

    var body: some View {
        let contrast = ChartContrast(self.colorSchemeContrast)
        let slices = self.caches.slices
        ZStack {
            RingView(
                segments: slices.map { slice in
                    RingView.Segment(
                        id: slice.entry.spokenName,
                        weight: slice.share,
                        color: Palette.color(slice.entry.family).opacity(self.opacity(of: slice.tone, in: contrast)),
                    )
                },
                innerRatio: 0.8,
                contrast: contrast,
                onSelect: { _ in },
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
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
        .accessibilityElement(children: .combine)
    }

    /// In the words the window's blocks have for it.
    private var nothingToClean: some View {
        VStack(spacing: 0) {
            Image(systemName: "checkmark")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(StatusColor.done.words)
                .padding(.bottom, 3)
            Text("Nothing")
                .font(.headline)
            Text("to clean")
                .font(.caption)
                .foregroundStyle(.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Nothing to clean")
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
