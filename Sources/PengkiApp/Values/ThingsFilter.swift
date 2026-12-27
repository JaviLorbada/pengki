/// Which of the biggest things a list shows.
enum ThingsFilter: CaseIterable, Identifiable {
    /// Those flagged as unused on their own screen.
    case gatheringDust
    case everything

    var id: Self {
        self
    }

    var title: String {
        switch self {
        case .gatheringDust:
            "Gathering dust"
        case .everything:
            "Everything"
        }
    }

    func includes(_ thing: BigThing) -> Bool {
        self == .everything || thing.recency == .unused
    }
}
