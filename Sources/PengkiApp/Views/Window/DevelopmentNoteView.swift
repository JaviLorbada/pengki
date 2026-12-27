import SwiftUI

/// The line a sheet that removes something for good adds in a development
/// build, in the account's own home; nothing anywhere else.
struct DevelopmentNoteView: View {
    @Environment(ScanModel.self) private var scan

    var body: some View {
        if let note = self.scan.developmentNote {
            Text(note)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
