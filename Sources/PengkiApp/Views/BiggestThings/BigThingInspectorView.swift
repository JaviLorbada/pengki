import SwiftUI

/// The inspector for the biggest things: the one selected, and a button that
/// opens it on its own screen, or moves it to the Trash when it has none.
struct BigThingInspectorView: View {
    @Environment(BiggestThingsViewModel.self) private var model

    var body: some View {
        if let thing = self.model.current {
            // Scrolls, so the column never asks the window for the height of
            // its text: at a small width that would be thousands of points.
            ScrollView { BigThingDetailsView(thing: thing) }
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .safeAreaBar(edge: .bottom) {
                    if let found = self.model.found(thing) {
                        LargeThingActionsView(found: found)
                    } else {
                        Button(thing.openTitle) {
                            self.model.open(thing)
                        }
                        .buttonStyle(.glass)
                        .controlSize(.large)
                        .frame(maxWidth: .infinity)
                        .padding(18)
                    }
                }
        } else {
            ContentUnavailableView(
                "Nothing to show",
                systemImage: "shippingbox",
                description: Text(self.model.emptyText),
            )
        }
    }
}
