import SwiftUI

struct BiggestThingsContentView: View {
    @Environment(BiggestThingsViewModel.self) private var model
    @AccessibilityFocusState private var spoken: BigThing.Place?

    var body: some View {
        @Bindable var model = self.model
        let things = self.model.things
        ExtrasCardView(title: "Biggest things", note: self.model.note, rowCount: things.count) {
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
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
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
                    ) {
                        self.model.open(thing)
                    }
                    .accessibilityFocused(self.$spoken, equals: thing.id)
                }
            }
        }
        .listKeys(
            "Biggest things",
            chosen: self.model.selectedPlace,
            spoken: self.$spoken,
            move: self.model.select,
        ) {
            if let current {
                self.model.open(current)
            }
        }
    }
}
