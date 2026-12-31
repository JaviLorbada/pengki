import SwiftUI

/// The biggest single things of every screen, and what else is big on the Mac,
/// in one list. The inspector shows the one selected, and opens it on its own
/// screen or in Finder; nothing is removed from here.
struct BiggestThingsView: View {
    @Environment(BiggestThingsViewModel.self) private var model

    var body: some View {
        ScrollView { BiggestThingsContentView() }
            .onChange(of: self.model.isLookDue, initial: true) {
                self.model.lookIfDue()
            }
    }
}
