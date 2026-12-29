import SwiftUI

/// How many days the Cleaned screen looks back, in the header.
struct CleanedPeriodPickerView: View {
    @Environment(CleanedViewModel.self) private var model

    var body: some View {
        @Bindable var model = self.model
        GlassPickerView(
            label: "Period",
            help: "How many days to look back",
            choices: CleanedPeriod.allCases,
            name: \.title,
            selection: $model.period,
        ) { period in
            Text(period.title)
                .padding(.horizontal, 12)
        }
    }
}
