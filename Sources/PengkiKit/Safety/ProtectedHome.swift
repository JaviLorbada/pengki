import Darwin
import Foundation

/// The home folder where deleting for good says first which build asks. A
/// development build protects the account's own, so nobody trying one loses
/// their caches without knowing; it can still delete there. A released build
/// protects none.
///
/// The account's home comes from the user database, not from `HOME`, which
/// is what a fake home changes. Folders are compared by what they are on the
/// disk, so a symlink or another letter case is still the same folder.
public enum ProtectedHome: Sendable, Equatable {
    /// A released build: it may delete wherever it is asked to.
    case nowhere
    /// The account's home, as the user database has it.
    case account(String)
    /// A development build that couldn't learn the account's home: any home
    /// might be it.
    case unknown

    /// This build's. Without a word on which build it is, it's a released
    /// one: the released tool has nothing to say so with.
    public static let current = ProtectedHome(
        inDevelopment: Self.isDebugBuild || [.current, .aroundTool].contains(where: \BuildIdentity.isDevelopment),
    )

    /// The same, but without a word on which build it is, it's a development
    /// one: the released app always says that it is released.
    public static let currentForApp = ProtectedHome(
        inDevelopment: Self.isDebugBuild || !BuildIdentity.current.isReleased,
    )

    public init(inDevelopment: Bool, accountHome: String? = Self.accountHome()) {
        self = inDevelopment ? accountHome.map(Self.account) ?? .unknown : .nowhere
    }

    /// Whether cleaning in `home` would reach the protected one: it is that
    /// folder, holds it or is inside it. A fake home is somewhere else, such
    /// as a temp folder. True when either can't be looked at.
    public func covers(_ home: String) -> Bool {
        switch self {
        case .nowhere:
            return false
        case .unknown:
            return true
        case let .account(account):
            guard let homes = FolderIdentity.andParents(of: home),
                  let accounts = FolderIdentity.andParents(of: account)
            else {
                return true
            }

            return homes.contains(accounts[0]) || accounts.contains(homes[0])
        }
    }

    /// What a question before deleting for good in `home` adds, or nil where
    /// it has nothing to add.
    func note(for home: String) -> String? {
        self.covers(home) ? "This is a development build, in your own home folder." : nil
    }

    private static var isDebugBuild: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    /// The home folder of the user this process runs as, from the user
    /// database; nil when it has none.
    public static func accountHome() -> String? {
        var buffer = [CChar](repeating: 0, count: 16384)
        // The entry points into the buffer, so its home is copied in here.
        let path: String? = buffer.withUnsafeMutableBufferPointer { buffer in
            var entry = unsafe passwd()
            var found: UnsafeMutablePointer<passwd>?
            guard unsafe getpwuid_r(getuid(), &entry, buffer.baseAddress, buffer.count, &found) == 0,
                  unsafe found != nil, let home = unsafe entry.pw_dir
            else {
                return nil
            }

            return unsafe String(cString: home)
        }
        return path.flatMap { $0.isEmpty ? nil : $0 }
    }
}
