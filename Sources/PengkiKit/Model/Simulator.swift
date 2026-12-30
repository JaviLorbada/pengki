/// A simulator, as `simctl list devices -j` lists it: one of those Xcode and
/// Simulator show, or one Xcode made on its own for previews or tests.
public struct Simulator: Sendable, Identifiable, Equatable, Codable {
    /// What simctl does to one simulator, named by its command: delete it, or
    /// erase its apps, data and settings and keep the device.
    public enum Action: String, Sendable {
        case delete
        case erase
    }

    /// How deleting or erasing one went.
    public enum Outcome: Sendable {
        case done
        /// It was running and simctl couldn't shut it down, so nothing went.
        case stillRunning
        /// simctl refused, or the simulator isn't as it was listed.
        case failed
    }

    /// Which of simctl's device sets a simulator is in.
    public enum DeviceSet: String, Sendable, Codable, CaseIterable {
        /// The simulators Xcode and Simulator show.
        case `default`
        /// The ones Xcode makes to show SwiftUI previews.
        case previews
        /// The clones Xcode makes to run tests in parallel.
        case testing

        /// What tells simctl to work in this set.
        var simctlArguments: [String] {
            self == .default ? [] : ["--set", self.rawValue]
        }
    }

    /// Its UDID.
    public let id: String
    public let name: String
    /// "iOS 27.1"
    public let runtime: String
    /// The state from simctl, including transitions such as "Shutting Down".
    public let state: String
    /// Its data, as simctl measures it: the apps on it and what they keep.
    public let kilobytes: Int64
    /// `YYYY-MM-DD`, nil when never used.
    public let lastUsedDay: String?
    /// Whole days since last use, nil when never used or the date doesn't parse.
    public let daysSinceUsed: Int?
    public let deviceSet: DeviceSet
    /// False when its runtime is gone, so it can't run: the Simulators item
    /// removes those, through `simctl delete unavailable`. True when simctl
    /// doesn't say.
    public let isAvailable: Bool
    /// `YYYY-MM-DD` in UTC, the day its device folder was made; nil when that
    /// can't be read. simctl doesn't say when it made a simulator, so this is
    /// the folder's birth time. A Time Machine restore or Migration Assistant
    /// makes the folder again, so a simulator brought over looks as new as the
    /// copy: younger than it is, never older.
    public let createdDay: String?
    /// Whole days since its device folder was made, nil when that can't be read.
    public let daysSinceCreated: Int?

    public init(
        id: String,
        name: String,
        runtime: String,
        state: String,
        kilobytes: Int64,
        lastUsedDay: String?,
        daysSinceUsed: Int?,
        deviceSet: DeviceSet,
        isAvailable: Bool,
        createdDay: String? = nil,
        daysSinceCreated: Int? = nil,
    ) {
        self.id = id
        self.name = name
        self.runtime = runtime
        self.state = state
        self.kilobytes = kilobytes
        self.lastUsedDay = lastUsedDay
        self.daysSinceUsed = daysSinceUsed
        self.deviceSet = deviceSet
        self.isAvailable = isAvailable
        self.createdDay = createdDay
        self.daysSinceCreated = daysSinceCreated
    }

    /// Why it looks unused, or nil when it doesn't: not used for `staleDays`
    /// or more, or never used and made that long ago. One never used whose
    /// age can't be told isn't flagged.
    public func flagReason(staleDays: Int) -> String? {
        if let days = self.daysSinceUsed {
            return days >= staleDays ? "Not used in \(days) days" : nil
        }
        guard self.lastUsedDay == nil, let days = self.daysSinceCreated, days >= staleDays else {
            return nil
        }

        return "Never used, made \(days) days ago"
    }

    public var isBooted: Bool {
        self.state == "Booted"
    }

    /// Whether simctl reports `Shutdown`, the fully shut-down state.
    public var isShutdown: Bool {
        self.state == "Shutdown"
    }
}
