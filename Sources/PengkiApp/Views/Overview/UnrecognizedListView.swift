import PengkiKit
import SwiftUI

/// The folders in a custom DerivedData location that Xcode didn't clearly
/// make, each with a caution sign and where it is, to reveal in Finder. The
/// first few when there are many. Nothing shows when there are none.
struct UnrecognizedListView: View {
    @Environment(UnrecognizedFoldersViewModel.self) private var folders
    let item: Item
    @State private var showsAll = false

    static let shown = 8

    var body: some View {
        let lines = self.folders.lines(of: self.item)
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                EyebrowView(text: "Not made by Xcode", isHeading: true)
                Text(
                    "Cleaning DerivedData leaves these alone. They may be your own projects, and building doesn't "
                        + "bring them back.",
                )
                .font(.caption)
                .foregroundStyle(.muted)
                .fixedSize(horizontal: false, vertical: true)
                ForEach(self.showsAll ? lines[...] : lines.prefix(Self.shown)) { line in
                    self.line(line)
                }
                if lines.count > Self.shown {
                    Button(self.showsAll ? "Show fewer" : "and \(lines.count - Self.shown) more") {
                        withAnimation(Motion.animation(.easeInOut(duration: 0.25))) { self.showsAll.toggle() }
                    }
                    .buttonStyle(.link)
                    .font(.caption2)
                    .accessibilityHint(
                        self.showsAll ? "Hides all but the first \(Self.shown) folders" : "Shows every folder",
                    )
                }
            }
        }
    }

    private func line(_ line: UnrecognizedFoldersViewModel.Line) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            // A dark mark on the yellow, as on a kept folder's row.
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.black, StatusColor.caution.color)
            VStack(alignment: .leading, spacing: 4) {
                Text(line.name)
                    .font(.callout)
                    // As the item's own size is, until this scan reaches it.
                    .foregroundStyle(line.isFromLastScan ? AnyShapeStyle(.muted) : AnyShapeStyle(.primary))
                    .help(line.isFromLastScan ? "From the last scan" : "")
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(line.place)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if let note = line.note {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.muted)
                }
                Button("Reveal in Finder") {
                    self.folders.reveal(line)
                }
                .buttonStyle(.link)
                .font(.caption)
                // The line is the stop, so the button isn't a second one.
                .focusable(false)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .inspectorLine(
            SpokenLine(name: line.name, size: "", details: [line.note, line.place], marked: nil),
            isStop: true,
        ) {
            self.folders.reveal(line)
        }
        .accessibilityHint("Reveals it in Finder")
        .contextMenu {
            FolderMenuView(path: line.id)
        }
    }
}
