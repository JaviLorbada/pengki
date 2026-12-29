/// How many days the Cleaned screen looks back, today included.
enum CleanedPeriod: Int, CaseIterable, Identifiable {
    case week = 7
    case month = 30
    case quarter = 90

    var id: Self {
        self
    }

    var days: Int {
        self.rawValue
    }

    /// How many of them a bar of the chart stands for.
    var daysInBar: Int {
        self == .quarter ? 7 : 1
    }

    /// "7 days".
    var title: String {
        "\(self.days) days"
    }
}
