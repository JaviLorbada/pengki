import PengkiKit
import SwiftUI

/// The folders in a custom DerivedData location that Xcode didn't clearly
/// make, each with a caution sign and where it is, to tick and clean on its
/// own, or to reveal in Finder. The first few when there are many. Nothing
/// shows when there are none, except what the last clean of them took.
struct UnrecognizedListView: View {
    @Environment(UnrecognizedFoldersViewModel.self) private var folders
    @Environment(CleaningModel.self) private var cleaning
    @Environment(ScanModel.self) private var scan
    let item: Item
    @State private var showsAll = false

    static let shown = 8

    var body: some View {
        let lines = self.folders.lines(of: self.item)
        let lastClean = self.cleaning.unrecognizedCleans[self.item]
        if !lines.isEmpty || lastClean != nil {
            VStack(alignment: .leading, spacing: 6) {
                EyebrowView(text: "Not made by Xcode", isHeading: true)
                if !lines.isEmpty {
                    Text(
                        "Cleaning DerivedData leaves these alone. They may be your own projects, and building doesn't "
                            + "bring them back."
                            + (lines.contains { $0.kept == nil } ? " Tick one to move it to the Trash." : ""),
                    )
                    .font(.caption)
                    .foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
                }
                if let lastClean {
                    self.lastClean(lastClean)
                }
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
        let ticks = self.folders.showsTick(line, of: self.item)
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            if ticks {
                Toggle("Mark \(line.name) for cleaning", isOn: Binding(
                    get: { self.folders.isMarked(line, of: self.item) },
                    set: { self.folders.setMarked(line, of: self.item, $0) },
                ))
                .toggleStyle(.checkbox)
                .labelsHidden()
                .disabled(!self.folders.canTick)
                // The line is the stop, so the box isn't a second one.
                .focusable(false)
                // The middle of the name, on one line or more, as on the
                // Overview's rows.
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] }
            }
            // A dark mark on the yellow, as on a kept folder's row.
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.black, StatusColor.caution.color)
                .accessibilityHidden(true)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] }
            VStack(alignment: .leading, spacing: 4) {
                WholeNameView(name: line.name)
                    .font(.callout)
                    // As the item's own size is, until this scan reaches it.
                    .foregroundStyle(line.isFromLastScan ? AnyShapeStyle(.muted) : AnyShapeStyle(.primary))
                    .help(line.isFromLastScan ? "From the last scan" : "")
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] }
                Text(line.place)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach([line.note, line.kept].compactMap(\.self), id: \.self) { note in
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.muted)
                        .fixedSize(horizontal: false, vertical: true)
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
            SpokenLine(
                name: line.name,
                size: "",
                details: [line.note, line.kept, line.place],
                marked: ticks ? self.folders.isMarked(line, of: self.item) : nil,
            ),
            isStop: true,
        ) {
            self.folders.press(line, of: self.item)
        }
        .accessibilityHint(ticks ? "" : "Reveals it in Finder")
        .accessibilityAction(named: "Reveal in Finder") {
            self.folders.reveal(line)
        }
        .contextMenu {
            FolderMenuView(path: line.id)
        }
    }

    /// "Moved 2 folders to the Trash.", with Put Back.
    private func lastClean(_ clean: UnrecognizedClean) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("Moved \(clean.summary) to the Trash.")
                .foregroundStyle(.muted)
            Button("Put Back") {
                Task {
                    await self.cleaning.putBackFolders(of: self.item)
                }
            }
            .buttonStyle(.link)
            .disabled(!self.scan.canBeginCleaning)
        }
        .font(.caption)
    }
}
