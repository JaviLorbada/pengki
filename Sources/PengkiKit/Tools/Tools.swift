/// Every outside tool the engine uses, injected so tests can replace each one.
public struct Tools: Sendable {
    public var simctl: any SimctlClient
    public var brew: any BrewClient
    public var xcodeDefaults: any XcodeDefaultsReading
    public var xcodeSelect: any XcodeSelectReading
    public var git: any GitClient
    public var runningApps: any RunningAppsChecking
    public var openFiles: any OpenFilesReading
    public var gradleUsers: any GradleUsersReading
    public var emulators: any EmulatorsReading
    public var lastUsedDates: any LastUsedDateReading
    public var trash: any TrashService
    public var freeSpace: any FreeSpaceReading
    /// The tools the runner behind these stopped that haven't ended yet.
    public let stopping: StoppingTools

    public init(
        simctl: any SimctlClient,
        brew: any BrewClient,
        xcodeDefaults: any XcodeDefaultsReading,
        xcodeSelect: any XcodeSelectReading,
        git: any GitClient,
        runningApps: any RunningAppsChecking,
        openFiles: any OpenFilesReading,
        gradleUsers: any GradleUsersReading,
        emulators: any EmulatorsReading,
        lastUsedDates: any LastUsedDateReading,
        trash: any TrashService,
        freeSpace: any FreeSpaceReading,
        stopping: StoppingTools = StoppingTools(),
    ) {
        self.simctl = simctl
        self.brew = brew
        self.xcodeDefaults = xcodeDefaults
        self.xcodeSelect = xcodeSelect
        self.git = git
        self.runningApps = runningApps
        self.openFiles = openFiles
        self.gradleUsers = gradleUsers
        self.emulators = emulators
        self.lastUsedDates = lastUsedDates
        self.trash = trash
        self.freeSpace = freeSpace
        self.stopping = stopping
    }

    /// The real tools, found through the environment's `PATH`.
    /// - Parameters:
    ///   - passthroughOutput: let `simctl delete` print to the terminal.
    ///   - command: under the original script's name, free space is read the
    ///     script's way, through `osascript`, and `brew cleanup` also removes
    ///     the dependencies nothing uses, as the script's does. Otherwise
    ///     macOS is asked directly, and brew keeps them.
    public static func live(
        environment: [String: String],
        passthroughOutput: Bool = false,
        command: CommandName = .product,
    ) -> Tools {
        let runner = LiveProcessRunner(environment: environment)
        let brewRunner = command == .original ? runner : runner.setting("HOMEBREW_NO_AUTOREMOVE", to: "1")
        return Tools(
            simctl: LiveSimctlClient(runner: runner, passthroughDeletes: passthroughOutput),
            brew: LiveBrewClient(runner: brewRunner),
            xcodeDefaults: LiveXcodeDefaults(runner: runner),
            xcodeSelect: LiveXcodeSelect(runner: runner),
            git: LiveGitClient(runner: runner),
            runningApps: PgrepRunningApps(runner: runner),
            openFiles: LiveOpenFiles(),
            gradleUsers: PgrepGradleUsers(runner: runner),
            emulators: PgrepEmulators(runner: runner),
            lastUsedDates: SpotlightLastUsedDates(),
            trash: SystemTrash(),
            freeSpace: command == .original ? OsascriptFreeSpace(runner: runner) : SystemFreeSpace(),
            stopping: runner.stopping,
        )
    }
}
