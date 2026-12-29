import SwiftUI

/// What was cleaned in the last days: how much, when, and of which caches.
struct CleanedView: View {
    @Environment(CleanedViewModel.self) private var model

    var body: some View {
        ScrollView { CleanedContentView() }
            .task {
                await self.model.refresh()
            }
    }
}
