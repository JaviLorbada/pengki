import PengkiKit

/// The folders Pengki's screens list already, for the look for what else is
/// big to leave out.
struct ListedFolders {
    let paths: Set<String>

    /// - Parameter home: the home folder, resolved.
    init(rows: [ScanRow], extras: Extras?, android: AndroidReport?, agents: [AgentTool]?, home: String) {
        var paths = rows.flatMap { ($0.result ?? $0.previous)?.paths ?? [] }
        if let extras {
            paths += extras.xcodes.map(\.path) + extras.worktrees.map(\.path)
            // simctl measures the simulators and the runtimes, which are in these.
            paths += [
                "CoreSimulator/Devices",
                "Xcode/UserData/Previews/Simulator Devices",
                "XCTestDevices",
            ].map { "\(home)/Library/Developer/\($0)" }
            paths.append("/Library/Developer/CoreSimulator")
        }
        paths += android?.all.map(\.path) ?? []
        paths += agents?.flatMap { $0.parts.flatMap(\.paths) } ?? []
        self.paths = Set(paths)
    }
}
