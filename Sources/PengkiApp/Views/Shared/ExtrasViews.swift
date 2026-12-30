import SwiftUI

// What the screens for things Pengki lists but never deletes on its own
// share: the cards, their columns and an empty row. The screens are in
// RuntimesViews.swift and XcodesViews.swift.

/// A card with a title line and rows, each as tall as its name needs. It tells
/// its rows which columns fit, so a narrow window drops columns instead of
/// making the card wider than its column.
struct ExtrasCardView<Rows: View, Accessory: View>: View {
    @Environment(\.cardWidth) private var width
    let title: String
    let note: String
    @ViewBuilder let rows: Rows
    /// What the title line holds at its end, such as a button.
    @ViewBuilder var accessory: Accessory

    var body: some View {
        VStack(spacing: 0) {
            self.titleLine
                .padding(.horizontal, 14)
                .frame(minHeight: 34)
            self.rows
        }
        .environment(\.extrasColumns, ExtrasColumns(width: self.width))
        // Its minimum never follows the width it last had.
        .frame(minWidth: 0, maxWidth: .infinity)
        .card()
    }

    /// The note beside the title while it fits there whole, under it otherwise.
    private var titleLine: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                self.titleText
                self.noteText.lineLimit(1)
                Spacer(minLength: 0)
                self.accessory
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 10) {
                    self.titleText
                    Spacer(minLength: 0)
                    self.accessory
                }
                self.noteText.fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 8)
        }
    }

    private var titleText: some View {
        Text(self.title).fontWeight(.semibold).lineLimit(1).layoutPriority(1)
    }

    private var noteText: some View {
        Text(self.note).font(.callout).foregroundStyle(.muted)
    }
}

extension ExtrasCardView where Accessory == EmptyView {
    init(title: String, note: String, @ViewBuilder rows: () -> Rows) {
        self.init(title: title, note: note, rows: rows) {
            EmptyView()
        }
    }
}

/// Which columns an extras row shows. The bar goes first, then the date, then
/// the words on its button: each before a long name's flag would be cut.
enum ExtrasColumns {
    case full
    case withoutBar
    case withoutDate
    case compact

    init(width: CGFloat) {
        self = switch width {
        case 770...:
            .full
        case 660...:
            .withoutBar
        case 560...:
            .withoutDate
        default:
            .compact
        }
    }

    var showsBar: Bool {
        self == .full
    }

    var showsDate: Bool {
        self == .full || self == .withoutBar
    }
}

extension EnvironmentValues {
    @Entry var extrasColumns = ExtrasColumns.compact
    /// How wide the screen's cards are, from the center column. A card can't
    /// read its own width and be as tall as its rows at once: read outside the
    /// scroll view, it doesn't change with a scroll bar the rows bring either.
    @Entry var cardWidth = WindowLayout.cardWidth(forCenterWidth: WindowLayout.centerMinimumWidth)
}

struct EmptyExtrasRowView: View {
    let text: String

    var body: some View {
        VStack(spacing: 0) {
            Divider().opacity(0.6)
            Text(self.text)
                .foregroundStyle(.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .frame(height: 40)
        }
    }
}
