import SwiftUI
@testable import PengkiApp

/// A view that reads whether a clean runs, as a button that waits for it does,
/// and says each time that changes whether the change moves.
struct CleanEndView: View {
    let scan: ScanModel
    let onChange: @MainActor (Bool) -> Void

    var body: some View {
        Text(verbatim: "\(self.scan.isCleaning)")
            .transaction(value: self.scan.isCleaning) { transaction in
                self.onChange(transaction.animation != nil)
            }
    }
}
