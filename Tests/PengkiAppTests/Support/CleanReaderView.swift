import SwiftUI
@testable import PengkiApp

/// A view that reads all that an item's end in a clean changes, as the
/// window does, and says each time it is drawn.
struct CleanReaderView: View {
    let app: AppCoordinator
    let onDraw: @MainActor () -> Void

    var body: some View {
        self.onDraw()
        return VStack {
            Text(verbatim: "\(self.app.scan.isCleaning) \(self.app.scan.rows.count) \(self.app.marks.marked.count)")
            Text(verbatim: "\(self.app.cleaning.trashedThisSession) \(self.app.cleaning.partsCleans.count)")
        }
    }
}
