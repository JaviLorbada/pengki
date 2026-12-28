/// Which of the biggest things a list shows.
enum ThingsFilter: CaseIterable, Identifiable {
    /// Those flagged as unused. An Xcode or an Android Studio is only here:
    /// its own screen just says when it was last opened.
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
