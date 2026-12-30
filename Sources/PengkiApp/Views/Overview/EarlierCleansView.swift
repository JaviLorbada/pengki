import PengkiKit
import SwiftUI

/// What was cleaned from an item before the last scan and is still in the
/// Trash, a line for each clean, with Put Back.
struct EarlierCleansView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    @Environment(CleaningModel.self) private var cleaning
    let item: Item

    var body: some View {
        let cleans = self.cleaning.earlierCleans(of: self.item)
        if !cleans.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(cleans) { clean in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(clean.sentence)
                            .foregroundStyle(.muted)
                            .fixedSize(horizontal: false, vertical: true)
                            .help(clean.folders.map(self.scan.tilde).joined(separator: "\n"))
                        Button("Put Back") {
                            Task {
                                await self.cleaning.putBack(clean, of: self.item)
                            }
                        }
                        .buttonStyle(.link)
                        .disabled(!self.overview.canPutBack)
                    }
                }
            }
            .font(.caption)
        }
    }
}
