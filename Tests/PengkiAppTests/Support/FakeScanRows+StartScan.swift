@testable import PengkiApp

extension FakeScanRows {
    /// Starts a scan, which empties the rows.
    func startScan() {
        self.isScanning = true
        self.rows = self.rows.mapValues { ScanRow(item: $0.item) }
    }
}
