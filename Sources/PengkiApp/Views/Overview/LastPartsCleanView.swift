import PengkiKit
import SwiftUI

/// What the last clean of an item's parts took, and its Put Back:
/// "Moved 2 projects to the Trash, 25.2 GB. Put Back"
struct LastPartsCleanView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(CleaningModel.self) private var cleaning
    let partsClean: PartsClean

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(self.sentence)
                .foregroundStyle(.muted)
            if self.partsClean.canPutBack {
                Button("Put Back") {
                    Task {
                        await self.cleaning.putBackParts(of: self.partsClean.before.item)
                    }
                }
                .buttonStyle(.link)
                .disabled(!self.overview.canPutBack)
            }
        }
        .font(.caption)
    }

    private var sentence: String {
        let size = SizeText.of(kilobytes: self.partsClean.kilobytes)
        return self.partsClean.canPutBack
            ? "Moved \(self.partsClean.summary) to the Trash, \(size)."
            : "Deleted \(self.partsClean.summary), \(size)."
    }
}
