import PengkiKit
import SwiftUI

/// What the inspector says about one of the biggest things.
struct BigThingDetailsView: View {
    @Environment(ScanModel.self) private var scan
    let thing: BigThing

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                DotView(color: self.thing.status.color)
                EyebrowView(text: self.thing.place.title)
            }
            Text(self.thing.name).font(.title3.weight(.semibold))
            Text(SizeText.of(kilobytes: self.thing.kilobytes))
                .font(.largeTitle.weight(.bold))
                .monospacedDigit()
            if let path = self.thing.place.path {
                InspectorSectionView("Where") {
                    Text(self.scan.tilde(path)).textSelection(.enabled)
                }
                if self.thing.leavesOut {
                    InspectorSectionView("Size") {
                        Text("Without the folders in it that are listed on their own, or that Pengki couldn't look in.")
                    }
                }
            } else if let detail = self.thing.detail {
                InspectorSectionView("About") {
                    Text(detail)
                }
            }
            if let lastUse = self.thing.lastUse {
                InspectorSectionView(self.thing.place.screen == nil ? "Last change" : "Last use") {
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
