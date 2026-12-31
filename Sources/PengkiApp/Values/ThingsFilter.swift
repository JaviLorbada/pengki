/// Which of the biggest things a list shows.
enum ThingsFilter: CaseIterable, Identifiable {
    /// Also what no other screen lists.
    case everything
    /// Those flagged as unused. An Xcode or an Android Studio is only here:
    /// its own screen just says when it was last opened.
    case gatheringDust

    var id: Self {
        self
    }

    var title: String {
        switch self {
        case .everything:
            "Everything"
        case .gatheringDust:
            "Gathering dust"
        }
    }

    func includes(_ thing: BigThing) -> Bool {
        self == .everything || thing.recency == .unused
    }
}
