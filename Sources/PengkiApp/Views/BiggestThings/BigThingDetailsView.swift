import PengkiKit
import SwiftUI

/// What the inspector says about one of the biggest things.
struct BigThingDetailsView: View {
    let thing: BigThing

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                DotView(color: StatusColor(lastUse: self.thing.recency).color)
                EyebrowView(text: self.thing.place.screen.title)
            }
            Text(self.thing.name).font(.title3.weight(.semibold))
            Text(SizeText.of(kilobytes: self.thing.kilobytes))
                .font(.largeTitle.weight(.bold))
                .monospacedDigit()
            if let detail = self.thing.detail {
                InspectorSectionView("About") {
                    Text(detail)
                }
            }
            if let lastUse = self.thing.lastUse {
                InspectorSectionView("Last use") {
                    BadgeView(text: lastUse, status: StatusColor(lastUse: self.thing.recency))
                }
            }
            InspectorSectionView("What happens") {
                Text(self.thing.whatHappens)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, WindowLayout.inspectorTopPadding)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
