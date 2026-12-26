import PengkiKit
import SwiftUI

/// The space to reclaim, in the ring's hole. A view of its own: while a
/// clean deletes an item it counts down, and only this number redraws. It
/// counts in place, and rolls once as the item ends: rolling digits are drawn
/// on the CPU, every frame, and the window waits for the display each time.
/// The roll runs at twice its pace and is over in 0.43 seconds: at its own,
/// digits take 0.95 whatever the duration says.
struct RingTotalView: View {
    @Environment(OverviewViewModel.self) private var overview
    let fontSize: CGFloat

    var body: some View {
        let kilobytes = self.overview.leftKilobytes
        Text(SizeText.of(kilobytes: kilobytes))
            .font(.system(size: self.fontSize, weight: .bold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .contentTransition(.numericText(value: Double(kilobytes)))
            .animation(
                self.overview.isCountingDown ? nil : Motion.animation(.easeInOut(duration: 0.4).speed(2)),
                value: kilobytes,
            )
    }
}
