extension LargeThingProtection {
    /// Why it stays, for after a colon: "it is in the Trash."
    public var reason: String {
        switch self {
        case .system:
            "it belongs to macOS or to every account on this Mac."
        case .place:
            "macOS or your apps expect this folder to be there."
        case .trash:
            "it is in the Trash."
        case .history:
            "a git repository keeps its history there."
        case .otherDisk:
            "it is another disk, or has one mounted in it."
        case .moved:
            "it isn't there any more."
        case .unseen:
            "Pengki couldn't look at it."
        case .administrator:
            "it needs an administrator's password, which Finder asks for."
        }
    }
}
