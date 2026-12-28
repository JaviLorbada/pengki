import PengkiKit
import SwiftUI

/// One of the biggest things: its name, when it was last used, its size and
/// the screen a click opens it on.
struct BigThingRowView: View {
    @Environment(\.extrasColumns) private var columns
    let thing: BigThing
    /// Its size beside the largest listed.
    let fraction: Double
    let isSelected: Bool
    let open: @MainActor () -> Void

    var body: some View {
        let status = StatusColor(lastUse: self.thing.recency)
        HStack(spacing: 12) {
            DotView(color: status.color)
            // What it belongs to gives way first, then when it was used,
            // then the name truncates.
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(self.thing.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle).layoutPriority(2)
                if let lastUse = self.thing.lastUse {
                    BadgeView(text: lastUse, status: status).layoutPriority(1)
                }
                if let detail = self.thing.detail {
                    Text(detail).font(.caption).foregroundStyle(.muted).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if self.columns.showsDate {
                Text(self.thing.place.screen.title)
                    .font(.callout)
                    .foregroundStyle(.muted)
                    .lineLimit(1)
                    .frame(width: 150, alignment: .leading)
            }
            if self.columns.showsBar {
                ThinBarView(fraction: self.fraction, color: status.color)
                    .frame(width: 100)
            }
            Text(SizeText.of(kilobytes: self.thing.kilobytes))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: 64, alignment: .trailing)
            Image(systemName: "chevron.forward")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.muted)
                .accessibilityHidden(true)
        }
        .selectableRow(selected: self.isSelected, label: self.thing.accessibilityLabel, select: self.open)
    }
}
