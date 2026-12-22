import Foundation

/// `simctl list devices -j` for each device set: the simulators Xcode and
/// Simulator show, and the ones Xcode makes for previews and tests.
struct SimctlDeviceSets: Sendable {
    let lists: [Simulator.DeviceSet: SimctlDeviceList]

    init(_ lists: [Simulator.DeviceSet: SimctlDeviceList] = [:]) {
        self.lists = lists
    }

    /// Each set's list, read once: the runtimes count their simulators in
    /// the default set's. None when simctl isn't there.
    init(simctl: any SimctlClient) async {
        guard simctl.isAvailable else {
            self.init()
            return
        }

        var lists: [Simulator.DeviceSet: SimctlDeviceList] = [:]
        for set in Simulator.DeviceSet.allCases {
            lists[set] = await SimctlDeviceList(simctl.devicesJSON(in: set) ?? Data())
        }
        self.init(lists)
    }

    /// Every simulator with a UDID, the largest first, with when its device
    /// folder was made when `files` can read it.
    func simulators(now: Date, files: (any FileSystemAccess)? = nil) -> [Simulator] {
        let simulators = Simulator.DeviceSet.allCases.flatMap { set in
            (self.lists[set]?.devices ?? []).compactMap { identifier, device -> Simulator? in
                guard let udid = device.udid else {
                    return nil
                }

                let created = files.flatMap { device.created(in: $0) }
                return Simulator(
                    id: udid,
                    name: device.name ?? "?",
                    runtime: RuntimeIdentifier(identifier).name,
                    state: device.state ?? "?",
                    kilobytes: device.kilobytes,
                    lastUsedDay: device.lastUsedDay,
                    daysSinceUsed: device.daysSinceUsed(now: now),
                    deviceSet: set,
                    isAvailable: device.isAvailable ?? true,
                    createdDay: created.map(DayFormat.utc),
                    daysSinceCreated: created.map { max(0, Int((now.timeIntervalSince($0) / 86400).rounded(.down))) },
                )
            }
        }
        return simulators.sorted { a, b in
            if a.kilobytes != b.kilobytes {
                return a.kilobytes > b.kilobytes
            }
            if a.name != b.name {
                return a.name < b.name
            }
            return a.id < b.id
        }
    }
}
