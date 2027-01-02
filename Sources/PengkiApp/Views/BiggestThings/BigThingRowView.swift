import PengkiKit
import SwiftUI

/// One of the biggest things: its name, when it was last used, its size and
/// the screen it is on, or what it is. A click selects it. One in the Trash has
/// Put Back.
struct BigThingRowView: View {
    @Environment(\.extrasColumns) private var columns
    let thing: BigThing
    /// Its size beside the largest listed.
    let fraction: Double
    let isSelected: Bool
    let select: @MainActor () -> Void
    var canPutBack = false
    /// For one in the Trash.
    var putBack: @MainActor () -> Void = {}

    var body: some View {
        HStack(alignment: .firstLine, spacing: 12) {
            DotView(color: self.thing.status.color)
            RowWordsView(name: self.thing.name) {
                if let lastUse = self.thing.lastUse {
                    BadgeView(text: lastUse, status: self.thing.lastUseStatus).rowReason()
                }
                if let detail = self.thing.detail {
                    RowDetailView(text: detail)
                }
            }
            if self.thing.isInTrash {
                Button("Put Back", action: self.putBack)
                    .controlSize(.small)
                    .rowControl()
                    .disabled(!self.canPutBack)
                    // The list is the stop: the inspector has it too.
                    .focusable(false)
            }
            if self.columns.showsDate {
                Text(self.thing.place.title)
                    .font(.callout)
                    .foregroundStyle(.muted)
                    .lineLimit(1)
                    .frame(width: 150, alignment: .leading)
            }
            if self.columns.showsBar {
                ThinBarView(fraction: self.fraction, color: self.thing.status.color)
                    .frame(width: 100)
            }
            Text(SizeText.of(kilobytes: self.thing.kilobytes))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: 64, alignment: .trailing)
        }
        .selectableRow(selected: self.isSelected, label: self.thing.accessibilityLabel, select: self.select)
        .contextMenu {
            if let path = self.thing.pathInFinder {
                FolderMenuView(path: path)
            }
        }
    }
}
