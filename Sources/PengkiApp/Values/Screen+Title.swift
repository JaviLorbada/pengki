import PengkiKit

extension Screen {
    /// What its header calls it.
    var title: String {
        switch self {
        case .overview:
            "Overview"
        case .cleaned:
            "Cleaned"
        case let .cache(family):
            family.name
        case .xcodeVersions:
            "Xcode versions"
        case .simulatorRuntimes:
            "Simulator runtimes"
        case .simulators:
            "Simulators"
        case .androidStudios:
            "Android Studio versions"
        case .androidSDK:
            "SDK and emulators"
        case .gradleCaches:
            "Gradle caches"
        case .worktrees:
            "Worktrees"
        case .biggestThings:
            "Biggest things"
        case let .agentTool(name):
            name
        }
    }
}
