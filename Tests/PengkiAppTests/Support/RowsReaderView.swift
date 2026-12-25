import SwiftUI
@testable import PengkiApp

/// A view that reads the scan's rows, as most of the window does, and says
/// each time it is drawn.
struct RowsReaderView: View {
    let scan: ScanModel
    let onDraw: @MainActor () -> Void

    var body: some View {
        self.onDraw()
        return Text(verbatim: "\(self.scan.rows.count)")
    }
}
