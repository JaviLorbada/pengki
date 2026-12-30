import PengkiKit
import SwiftUI

/// The build folders the scan kept because each holds a git repository,
/// each by the project it belongs to, with its size and where the
/// repository sits in it, to tick and clean on its own. Nothing shows when
/// the item kept none.
struct KeptListView: View {
    @Environment(KeptFoldersViewModel.self) private var kept
    let item: Item
    let pointedOut: PointedOut?

    /// The kept folder opened from the biggest things.
    private func pointedOut(_ line: KeptFoldersViewModel.Line) -> PointedOut? {
        self.pointedOut.flatMap { $0.isLine(line.part, of: .kept) ? $0 : nil }
    }

    var body: some View {
        let lines = self.kept.lines(of: self.item)
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                EyebrowView(text: "Kept", isHeading: true)
                ForEach(lines) { line in
                    self.line(line)
                }
                Text(
                    "Your project's repository ignores a build folder, so it can't see a clone's edits or commits. "
                        + "Check one before you clean it.",
                )
                .font(.caption)
                .foregroundStyle(.muted)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func line(_ line: KeptFoldersViewModel.Line) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if self.kept.showsTicks(for: self.item) {
                Toggle("Mark \(line.name) for cleaning", isOn: Binding(
                    get: { self.kept.isMarked(line, of: self.item) },
                    set: { self.kept.setMarked(line, of: self.item, $0) },
                ))
                .toggleStyle(.checkbox)
                .labelsHidden()
                .disabled(!self.kept.canTick)
                // The line is the stop, so the box isn't a second one.
                .focusable(false)
                // The middle of the name, on one line or more, as on the
                // Overview's rows.
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] }
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    WholeNameView(name: line.name)
                    Spacer(minLength: 4)
                    Text(line.size)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                .font(.callout)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] }
                // Whole, on as many lines as it takes; Copy Path copies it.
                Text(line.path)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Text(line.reason)
                    .font(.caption)
                    .foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if let pointedOut = self.pointedOut(line) {
                    OpenedNoteView(pointedOut: pointedOut, item: self.item)
                }
            }
        }
        .padding(.vertical, 4)
        .openedLine(self.pointedOut(line) != nil)
        .inspectorLine(self.spoken(line), isStop: self.kept.showsTicks(for: self.item)) {
            self.kept.toggle(line, of: self.item)
        }
        .contextMenu {
            if case let .folder(path) = line.part {
                FolderMenuView(path: path)
            }
        }
    }

    /// "ferris", "8 MB, holds a git repository, ferris, ~/ferris/target, not marked".
    private func spoken(_ line: KeptFoldersViewModel.Line) -> SpokenLine {
        let ticks = self.kept.showsTicks(for: self.item)
        return SpokenLine(
            name: line.name,
            size: line.size,
            details: [line.reason, line.path, self.pointedOut(line)?.note],
            marked: ticks ? self.kept.isMarked(line, of: self.item) : nil,
        )
    }
}
