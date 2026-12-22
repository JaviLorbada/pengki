import SwiftUI

/// What a right-click on one of the inspector's folders offers: Reveal in
/// Finder, as the inspector's own menu does, and Copy Path, as selecting
/// the path and copying it does.
struct FolderMenuView: View {
    @Environment(OverviewViewModel.self) private var overview
    let path: String

    var body: some View {
        Button("Reveal in Finder", systemImage: "folder") {
            self.overview.reveal(self.path)
        }
        Button("Copy Path", systemImage: "doc.on.doc") {
            self.overview.copyPath(self.path)
        }
    }
}
