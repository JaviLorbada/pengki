import Dispatch
import System

/// Tells which folders in a custom DerivedData location never go, even
/// picked by themselves. That location can be any folder, `~/Library/Developer/Xcode`
/// too, so listing one isn't enough to clean it.
struct ProtectedFolders {
    /// Why a folder stays, and what in it says so.
    struct Reason {
        let protection: FolderProtection
        /// The folder itself, or the archive, app or emulator in it.
        let path: String
    }

    let policy: PathPolicy
    let environment: [String: String]
    let git: any GitClient
    /// What an Android SDK has at its top. Which ones depends on what was
    /// installed, so any two say it is one; someone can keep a
    /// `platform-tools` on its own.
    private let sdkParts: Set = [
        "build-tools", "cmdline-tools", "emulator", "ndk", "platform-tools", "platforms", "system-images",
    ]

    /// Why `folder`, resolved, stays; nil when it can go.
    /// - Parameter levels: how deep to look for what is never cleaned. Two
    ///   find Xcode's `Archives/<date>/<name>.xcarchive`, for a scan; nil
    ///   looks all the way, right before a clean.
    func reason(for folder: String, levels: Int?) async -> Reason? {
        await self.reason(for: folder, around: self.around(folder), levels: levels)
    }

    /// The same, where `around` is what the folder is inside, looked for once
    /// for all the folders beside it.
    func reason(for folder: String, around: Reason?, levels: Int?) async -> Reason? {
        if self.isSystems(folder) {
            return Reason(protection: .system, path: folder)
        }
        if let around {
            return around
        }

        let untracked = await GitTracking.isUntracked(
            folder, environment: self.environment, git: self.git, policy: self.policy, warn: { _ in },
        )
        guard untracked else {
            return Reason(protection: .tracked, path: folder)
        }

        // Last, so that what arrives while git answers is seen too.
        return await self.held(in: folder, levels: levels)
    }

    /// Whether it is in `~/Library` or a hidden folder of the home folder, or
    /// is one of them.
    private func isSystems(_ folder: String) -> Bool {
        guard self.policy.isStrictlyInsideHome(folder) else {
            return true
        }

        let first = folder.removingPrefix("\(self.policy.homeReal)/").pathNames.first ?? ""
        return first.hasBytePrefix(".") || first.lowercased() == "library"
    }

    /// The archive, app, SDK or emulator that `folder` is inside, when the
    /// location is in one.
    func around(_ folder: String) -> Reason? {
        var parent = FileSystem.dirname(folder)
        while self.policy.isStrictlyInsideHome(parent) {
            let name = FileSystem.basename(parent)
            if let protection = self.isSDK(parent) ? .tools : self.protection(ofFolderNamed: name, isApp: true) {
                return Reason(protection: protection, path: parent)
            }
            parent = FileSystem.dirname(parent)
        }
        return nil
    }

    private func isSDK(_ folder: String) -> Bool {
        // The usual names too, for a folder that can be opened but not listed.
        let names = self.sdkParts.union(FileSystem.childNames(folder))
        let parts = names.filter { name in
            let part = "\(folder)/\(name)"
            return self.sdkParts.contains(name.lowercased())
                && (FileSystem.isDirectory(part) || FileSystem.isSymlink(part))
        }
        return Set(parts.map { $0.lowercased() }).count > 1
    }

    /// The first thing in `folder` that never goes, itself included, or what
    /// can't be read in it when there is none, from a walk on a GCD thread,
    /// as the measurer's is.
    private func held(in folder: String, levels: Int?) async -> Reason? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var found: Reason?
                var unreadable: Reason?
                var finished = false
                var sdkParts: [String: String] = [:]
                FileTree().walk(folder) { entry in
                    // The folder itself comes again last, unless the walk
                    // couldn't start or broke off.
                    if entry.level == 0, entry.kind != .directory {
                        finished = true
                    }
                    // One already gone is nothing to keep.
                    if [.unreadable, .error].contains(entry.kind), entry.error != .noSuchFileOrDirectory {
                        unreadable = unreadable ?? Reason(protection: .unreadable, path: entry.path)
                    }
                    // A part can be a link to another disk, missing or not.
                    let isSDKPart = entry.level > 0 && self.sdkParts.contains(entry.name.lowercased())
                    guard entry.kind == .directory || isSDKPart && FileSystem.isSymlink(entry.path) else {
                        return .proceed
                    }

                    if let protection = self.protection(ofFolderNamed: entry.name, isApp: entry.level == 0) {
                        found = Reason(protection: protection, path: entry.path)
                        return .stop
                    }
                    if isSDKPart {
                        let parent = FileSystem.dirname(entry.path)
                        let part = entry.name.lowercased()
                        if let other = sdkParts.updateValue(part, forKey: parent), other != part {
                            found = Reason(protection: .tools, path: parent)
                            return .stop
                        }
                    }
                    return entry.level == levels ? .skipChildren : .proceed
                }
                if !finished {
                    unreadable = unreadable ?? Reason(protection: .unreadable, path: folder)
                }
                continuation.resume(returning: found ?? unreadable)
            }
        }
    }

    /// What a folder's name says it is.
    /// - Parameter isApp: whether any app counts. One in a project is most
    ///   often one it built, so only an Xcode or an Android Studio does there.
    private func protection(ofFolderNamed name: String, isApp: Bool) -> FolderProtection? {
        let name = name.lowercased()
        if name.hasSuffix(".xcarchive") {
            return .archives
        }
        if name.hasSuffix(".app") {
            let isTool = name.hasPrefix("xcode") || name.hasPrefix("android studio")
            return isTool || isApp ? .tools : nil
        }
        // Android's own names, so one is enough.
        let isSDKPart = ["cmdline-tools", "platform-tools", "system-images"].contains(name)
        return name.hasSuffix(".avd") || isSDKPart ? .tools : nil
    }
}

extension ProtectedFolders.Reason {
    /// The warning when a clean leaves `folder` for it.
    func warning(_ folder: String, policy: PathPolicy) -> String {
        let shown = policy.tilde(self.path)
        let place = self.path.bytesEqual(folder)
            ? ""
            : folder.hasBytePrefix("\(self.path)/") ? ", and it is inside \(shown)" : ", and it holds \(shown)"
        let why = switch self.protection {
        case .system:
            "Pengki never cleans your Library, or your home folder's hidden folders, from here."
        case .archives:
            "Pengki never cleans Xcode Archives\(place)."
        case .tools:
            "Pengki never cleans apps, or Android's SDK and emulators\(place)."
        case .tracked:
            "git tracks files in it, or couldn't say."
        case .unreadable:
            "Pengki couldn't look all through it, and never cleans what it isn't sure about."
        }
        return "Skipped \(policy.tilde(folder)): \(why)"
    }
}
