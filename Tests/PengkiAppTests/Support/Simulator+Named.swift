import Foundation
import PengkiKit

extension Simulator {
    /// A simulator as the scan lists it, last used `daysAgo` days before the
    /// sample data's today, or never, and made `madeDaysAgo` days before it,
    /// or at a time that can't be told.
    init(
        named name: String,
        runtime: String = "iOS 27.1",
        state: String = "Shutdown",
        kilobytes: Int64,
        daysAgo: Int?,
        set: DeviceSet = .default,
        available: Bool = true,
        madeDaysAgo: Int? = nil,
    ) {
        // The day so many days before the sample data's today.
        let day = { (days: Int) in DayFormat.utc(Date(timeIntervalSince1970: 1_792_000_000 - Double(days) * 86400)) }
        self.init(
            id: "UDID-\(name)",
            name: name,
            runtime: runtime,
            state: state,
            kilobytes: kilobytes,
            lastUsedDay: daysAgo.map(day),
            daysSinceUsed: daysAgo,
            deviceSet: set,
            isAvailable: available,
            createdDay: madeDaysAgo.map(day),
            daysSinceCreated: madeDaysAgo,
        )
    }
}
