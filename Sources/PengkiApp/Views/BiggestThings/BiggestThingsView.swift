import SwiftUI

/// The biggest single things of every screen in one list. Each opens on its
/// own screen; nothing is removed from here.
struct BiggestThingsView: View {
    var body: some View {
        ScrollView { BiggestThingsContentView() }
    }
}
