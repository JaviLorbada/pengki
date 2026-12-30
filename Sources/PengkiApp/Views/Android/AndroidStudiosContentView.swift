import PengkiKit
import SwiftUI

/// The Android Studio installs, only listed.
struct AndroidStudiosContentView: View {
    @Environment(ScanModel.self) private var scan

    var body: some View {
        AndroidScreenView("Android Studio versions") { spoken in
            AndroidCardView(
                title: "Android Studio",
                note: "",
                entries: self.scan.android?.studios ?? [],
                empty: "No Android Studio found in the applications folders.",
                spoken: spoken,
            )
        }
    }
}
