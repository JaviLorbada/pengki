import PengkiKit
import SwiftUI

/// A sidebar row's size, or a dash until there is one.
struct SidebarSizeView: View {
    let kilobytes: Int64?
    /// False leaves a size of zero out rather than saying "Zero KB".
    var showsZero = true

    var body: some View {
        let text = self.kilobytes.map { $0 == 0 && !self.showsZero ? "" : SizeText.of(kilobytes: $0) }
        Text(text ?? "–")
            .font(.callout)
            .monospacedDigit()
            .foregroundStyle(.muted)
            .inPlaceAtOnce(as: text)
    }
}
