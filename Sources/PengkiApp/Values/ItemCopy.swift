import PengkiKit

/// The words the window uses for each item.
extension Item {
    /// Short enough for "Clean ..." buttons, the scan capsule and treemap cells.
    var shortName: String {
        switch self {
        case .derivedData:
            "DerivedData"
        case .compilationCache:
            "Compilation cache"
        case .sourcePackages:
            "Package checkouts"
        case .simulators:
            "Simulators"
        case .deviceInstalls:
            "Device install cache"
        case .deviceSupport:
            "Device Support"
        case .swiftpmCache:
            "SwiftPM cache"
        case .swiftpmBuilds:
            ".build folders"
        case .xcodeBuilds:
            "Xcode build folders"
        case .gradleBuilds:
            "Gradle build folders"
        case .cocoapodsPods:
            "Pods folders"
        case .cargoBuilds:
            "Cargo target folders"
        case .nodeModules:
            "node_modules folders"
        case .npmCache:
            "npm cache"
        case .homebrew:
            "Homebrew"
        case .toolCaches:
            "Tool caches"
        }
    }

    /// What the question before a clean calls what goes of it, where "Homebrew"
    /// or "Simulators" alone would read as all of it.
    /// - Parameter leads: whether it starts the line, with a capital if it is
    ///   an ordinary word; "npm cache" and ".build folders" never have one.
    func questionName(leads: Bool) -> String {
        switch self {
        case .homebrew:
            "Homebrew's old versions"
        case .simulators:
            "\(leads ? "S" : "s")imulators without a runtime"
        case .compilationCache,
             .deviceInstalls,
             .sourcePackages,
             .toolCaches:
            leads ? self.shortName : self.shortName.prefix(1).lowercased() + self.shortName.dropFirst()
        default:
            self.shortName
        }
    }

    /// What it is, then what happens after a clean, for the line under its
    /// name in Settings: `whatHappens` in few enough words to fit there.
    var summary: String {
        switch self {
        case .derivedData:
            "What Xcode builds and indexes for each project. The next build is slower."
        case .compilationCache:
            "Compiled code that Xcode builds share. The next build is slower."
        case .sourcePackages:
            "Swift packages that Xcode builds share. Downloaded again when needed."
        case .swiftpmCache:
            "A copy of every Swift package you've used. Downloaded again when needed."
        case .deviceSupport:
            "For debugging on devices with an older OS. Copied again when one connects."
        case .simulators:
            "Simulators that can't start: their OS version is gone. Nothing to redo."
        case .swiftpmBuilds:
            "Builds of your own Swift packages. The next swift build is slower."
        case .homebrew:
            "What Homebrew keeps after updates and installs. Nothing to redo."
        case .xcodeBuilds:
            "Builds made with xcodebuild, next to a project. The next one is slower."
        case .npmCache:
            "Packages npm has downloaded. Downloaded again when needed."
        case .deviceInstalls:
            "Cached app installs for your devices. The next install makes them again."
        case .toolCaches:
            "Caches of CocoaPods, Playwright and others. Each tool fills its own again."
        case .gradleBuilds:
            "Builds of Gradle projects, such as Android apps. The next one is slower."
        case .cocoapodsPods:
            "An Xcode project's libraries. It won't build until you run pod install."
        case .cargoBuilds:
            "Builds of Rust projects. The next build compiles everything again."
        case .nodeModules:
            "A JavaScript project's packages. It won't run until you install them again."
        }
    }

    /// What cleaning it does, for the inspector, under its cost.
    var whatHappens: String {
        switch self {
        case .derivedData:
            "Build products, indexes, package checkouts and the shared compilation and module caches. The first "
                + "build after cleaning is slower. Swift packages come back from the SwiftPM cache, or from the "
                + "internet if they aren't in it."
        case .compilationCache:
            "Compilation results that Xcode builds share across checkouts, outside DerivedData. The first "
                + "build after cleaning is slower."
        case .sourcePackages:
            "Package checkouts and artifacts that Xcode builds share. The next package resolve fetches what it "
                + "needs."
        case .swiftpmCache:
            "Shared clones of every package you have resolved. The next package resolve fetches what it needs."
        case .deviceSupport:
            "Debug symbols for older OS versions. The newest version per device model stays; Xcode copies an older "
                + "one's symbols again when a device that runs it connects."
        case .simulators:
            "Simulator devices whose OS version is no longer installed, so they cannot boot. Removed through "
                + "simctl, never with rm, so they can't be put back."
        case .swiftpmBuilds:
            "Build output and package checkouts of local packages. Folders tracked in git are skipped. The next "
                + "swift build is slower. Swift packages come back from the SwiftPM cache, or from the internet if "
                + "they aren't in it."
        case .homebrew:
            "Old versions and downloads. Homebrew measures and removes them itself, so they can't be put back."
        case .xcodeBuilds:
            "Output xcodebuild left next to a project. Only folders holding real Xcode output count; other folders "
                + "called build are left alone. The next xcodebuild there is slower. Swift packages come back from the "
                + "SwiftPM cache, or from the internet if they aren't in it."
        case .npmCache:
            "Downloaded packages and npx runs. npm fetches again on the next install."
        case .deviceInstalls:
            "Cached app installs for physical devices. The next install to a device makes them again."
        case .toolCaches:
            "Caches of CocoaPods, Carthage, Sourcery, Playwright and JetBrains Toolbox: mostly downloads, and the "
                + "code Sourcery parsed. Each tool fills its own again when needed."
        case .gradleBuilds:
            "Build output next to a Gradle file. The next Gradle build is slower."
        case .cocoapodsPods:
            "Libraries CocoaPods installed for an Xcode project. Folders tracked in git are skipped. Run pod "
                + "install to get them back from the Podfile.lock; the project doesn't build until then."
        case .cargoBuilds:
            "Build output of Rust projects. Folders tracked in git are skipped. Comes back on the next cargo build, "
                + "which compiles every dependency again."
        case .nodeModules:
            "Packages installed for a JavaScript project. Folders tracked in git are skipped. Run npm install, or "
                + "yarn or pnpm, to get them back; the project doesn't run until then."
        }
    }

    /// What cleaning it costs afterwards.
    var cleaningCost: CleaningCost {
        switch self {
        // Old versions, and what can't run any more.
        case .homebrew,
             .simulators:
            .nothing
        // Device Support too: Xcode copies a version's symbols again for a
        // device that still runs it. And builds with package checkouts, which
        // SwiftPM and Xcode copy again from the SwiftPM cache.
        case .cargoBuilds,
             .compilationCache,
             .derivedData,
             .deviceInstalls,
             .deviceSupport,
             .gradleBuilds,
             .swiftpmBuilds,
             .xcodeBuilds:
            .rebuild
        case .cocoapodsPods,
             .nodeModules,
             .npmCache,
             .sourcePackages,
             .swiftpmCache,
             .toolCaches:
            .download
        }
    }

    /// Items whose own tool deletes them, so the Trash can't hold them.
    var cleanedByItsTool: Bool {
        self == .simulators || self == .homebrew
    }

    /// Whether the inspector lists its folders to tick one by one, as it
    /// does DerivedData's parts.
    var cleansByFolder: Bool {
        switch self {
        case .compilationCache,
             .sourcePackages,
             .swiftpmBuilds,
             .xcodeBuilds,
             .gradleBuilds,
             .cocoapodsPods,
             .cargoBuilds,
             .nodeModules:
            true
        default:
            false
        }
    }

    /// Whether each of its folders belongs to a project, which names it.
    var isInProjects: Bool {
        self.cleansByFolder && self != .compilationCache && self != .sourcePackages
    }

    /// Whether Xcode builds into it, so cleaning part of it while Xcode is
    /// open asks first: Xcode may have that project open.
    var xcodeBuildsInto: Bool {
        self == .derivedData || self == .xcodeBuilds
    }
}

extension CleaningCost {
    /// In few words, on a line of its own in the inspector.
    var line: String {
        switch self {
        case .nothing:
            "Nothing to redo"
        case .rebuild:
            "Rebuilds"
        case .download:
            "Downloads again"
        }
    }
}

extension SizeText {
    /// A disk's capacity, in whole gigabytes once it is that big: "995 GB".
    static func wholeGigabytes(kilobytes: Int64) -> String {
        let bytes = kilobytes * 1024
        return bytes >= 999_500_000 ? "\((bytes + 500_000_000) / 1_000_000_000) GB" : self.of(bytes: bytes)
    }
}
