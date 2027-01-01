import PengkiKit
import SwiftUI

/// The folders in `~/.gradle`, each to move to the Trash, and above them those
/// that went, with Put Back.
struct GradleCachesContentView: View {
    @Environment(AndroidViewModel.self) private var android
    @Environment(ScanModel.self) private var scan

    var body: some View {
        AndroidScreenView(
            "Gradle caches",
            footer: "Each goes only when you move it to the Trash here. Cleaning everything leaves them alone.",
        ) { spoken in
            TrashNoticeView(
                trashed: self.android.trashedText,
                problem: self.android.problem,
                block: self.android.removalBlock,
                putBack: self.android.putBack,
            )
            AndroidCardView(
                title: "~/.gradle",
                note: "shared by every Gradle project",
                entries: self.scan.android?.gradleCaches ?? [],
                empty: "No Gradle caches in ~/.gradle.",
                spoken: spoken,
            )
        }
    }
}
