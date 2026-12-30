/// Why a worktree with another disk mounted in it can't go, and what to do
/// about it. Nil with no such disk.
struct MountedDiskNote {
    let text: String?

    /// `disks` is where they are in the worktree; nil when macOS couldn't tell.
    init(_ disks: [String]?) {
        guard let disks else {
            self.text = "Pengki couldn't check whether another disk is mounted in it, and removing it would delete "
                + "that disk's files too. Try again in a moment."
            return
        }

        switch disks.count {
        case 0:
            self.text = nil
        case 1:
            self.text = "Another disk is mounted in it, at \(disks[0]), and removing it would delete that disk's files "
                + "too. Eject the disk, and it can go."
        default:
            self.text = "Other disks are mounted in it, at \(CleanPrompt.names(disks)), and removing it would delete "
                + "their files too. Eject them, and it can go."
        }
    }
}
