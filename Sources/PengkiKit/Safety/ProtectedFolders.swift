import Dispatch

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

    /// Why `folder`, resolved, stays; nil when it can go.
    /// - Parameter levels: how deep to look for what is never cleaned. Two
    ///   find Xcode's `Archives/<date>/<name>.xcarchive`, for a scan; nil
    ///   looks all the way, right before a clean.
    func reason(for folder: String, levels: Int?) async -> Reason? {
        if self.isSystems(folder) {
            return Reason(protection: .system, path: folder)
        }
        if let held = await self.held(in: folder, levels: levels) {
            return held
        }

        let untracked = await GitTracking.isUntracked(
            folder, environment: self.environment, git: self.git, policy: self.policy, warn: { _ in },
        )
        return untracked ? nil : Reason(protection: .tracked, path: folder)
    }

    /// Whether it is in `~/Library` or a hidden folder of the home folder, or
    /// is one of them.
    private func isSystems(_ folder: String) -> Bool {
        guard self.policy.isStrictlyInsideHome(folder) else {
            return true
        }

        let first = folder.dropFirst(self.policy.homeReal.count + 1).prefix { $0 != "/" }
        return first.hasPrefix(".") || first.lowercased() == "library"
    }

    /// The first thing in `folder` that never goes, itself included, from a
    /// walk on a GCD thread, as the measurer's is.
    private func held(in folder: String, levels: Int?) async -> Reason? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var found: Reason?
                FileTree().walk(folder) { entry in
                    guard entry.kind == .directory else {
                        return .proceed
                    }

                    if let protection = self.protection(of: entry) {
                        found = Reason(protection: protection, path: entry.path)
                        return .stop
                    }
                    return entry.level == levels ? .skipChildren : .proceed
                }
                continuation.resume(returning: found)
            }
        }
    }

    /// What a folder's name says it is. An app in a project is most often
    /// one it built, so only an Xcode or an Android Studio counts there.
    private func protection(of entry: FileTree.Entry) -> FolderProtection? {
        let name = entry.name.lowercased()
        if name.hasSuffix(".xcarchive") {
            return .archives
        }
        if name.hasSuffix(".app") {
            let isTool = name.hasPrefix("xcode") || name.hasPrefix("android studio")
            return isTool || entry.level == 0 ? .tools : nil
        }
        // Every Android SDK has its `platform-tools`.
        return name.hasSuffix(".avd") || name == "platform-tools" ? .tools : nil
    }
}

extension ProtectedFolders.Reason {
    /// The warning when a clean leaves `folder` for it.
    func warning(_ folder: String, policy: PathPolicy) -> String {
        let place = self.path.bytesEqual(folder) ? "" : ", and it holds \(policy.tilde(self.path))"
        let why = switch self.protection {
        case .system:
            "Pengki never cleans your Library, or your home folder's hidden folders, from here."
        case .archives:
            "Pengki never cleans Xcode Archives\(place)."
        case .tools:
            "Pengki never cleans apps, or Android's SDK and emulators\(place)."
        case .tracked:
            "git tracks files in it, or couldn't say."
        }
        return "Skipped \(policy.tilde(folder)): \(why)"
    }
}
