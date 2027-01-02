import SwiftUI

struct BiggestThingsContentView: View {
    @Environment(BiggestThingsViewModel.self) private var model
    @AccessibilityFocusState private var spoken: BigThing.Place?

    var body: some View {
        @Bindable var model = self.model
        let things = self.model.things
        VStack(alignment: .leading, spacing: 14) {
            LargeThingsNoticeView()
            ExtrasCardView(title: "Biggest things", note: self.model.note) {
                if things.isEmpty {
                    EmptyExtrasRowView(text: self.model.emptyText)
                } else {
                    self.rows(things)
                }
            } accessory: {
                Picker("Show", selection: $model.filter) {
                    ForEach(ThingsFilter.allCases) { filter in
                        Text(filter.title).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                .controlSize(.small)
                .labelsHidden()
                .fixedSize()
            }
            if let refused = self.model.lookSummary?.refused {
                Text(refused)
                    .font(.caption)
                    .foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
    }

    private func putBack(_ thing: BigThing) {
        Task {
            await self.model.putBack(thing)
        }
    }

    private func rows(_ things: [BigThing]) -> some View {
        let largest = things.map(\.kilobytes).max() ?? 1
        let current = self.model.current
        return VStack(spacing: 0) {
            ForEach(things) { thing in
                DividedRowView {
                    BigThingRowView(
                        thing: thing,
                        fraction: Double(thing.kilobytes) / Double(largest),
                        isSelected: thing.id == current?.id,
                        select: { self.model.select(thing) },
                        canPutBack: self.model.removal.block == nil,
                        putBack: { self.putBack(thing) },
                    )
                    .accessibilityFocused(self.$spoken, equals: thing.id)
                }
            }
        }
        .listKeys(
            "Biggest things",
            chosen: self.model.selectedPlace,
            spoken: self.$spoken,
            move: self.model.select,
        )
    }
}
