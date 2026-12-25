/// Build folders are deleted only when git provably tracks nothing in them.
enum GitTracking {
    /// True only when it's certain git tracks nothing in `folder`: no git
    /// repository contains it, or git answers that none of its files are
    /// tracked. When the environment points git at a repository, both that one
    /// and the project's own have to say so. If git can't answer (corrupt
    /// index, unsafe ownership, a `.git` symlink to a missing disk, git
    /// missing), warns and returns false so the folder is kept.
    static func isUntracked(
        _ folder: String,
        environment: [String: String],
        git: any GitClient,
        policy: PathPolicy,
        warn: (String) -> Void,
    ) async -> Bool {
        let parent = FileSystem.dirname(folder)
        let insideRepository = self.isInsideRepository(parent)

        // Shortcut: no repository can contain the folder when git isn't pointed
        // at one through the environment and no parent has a .git entry.
        if !insideRepository, (environment["GIT_DIR"] ?? "").isEmpty, (environment["GIT_WORK_TREE"] ?? "").isEmpty {
            return true
        }

        // The variables git runs without, once for each repository to ask.
        var questions: [[String]] = [[]]
        if insideRepository, self.repositoryVariables.contains(where: { environment[$0] != nil }) {
            questions.append(self.repositoryVariables)
        }

        for variables in questions {
            let name = FileSystem.basename(folder)
            guard let tracked = await git.trackedFiles(in: parent, named: name, ignoring: variables) else {
                warn("Skipped \(policy.tilde(folder)): couldn't check whether git tracks it.")
                return false
            }

            if !tracked.isEmpty {
                return false
            }
        }

        return true
    }

    /// Whether `directory` or a folder above it has a `.git` entry, counting
    /// `.git` symlinks whose target is missing.
    private static func isInsideRepository(_ directory: String) -> Bool {
        var probe = directory
        while !FileSystem.existsOrIsSymlink("\(probe)/.git") {
            if probe == "/" {
                return false
            }
            probe = FileSystem.dirname(probe)
        }
        return true
    }

    /// The variables that tie git to one repository, as
    /// `git rev-parse --local-env-vars` lists them.
    private static var repositoryVariables: [String] {
        [
            "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_COMMON_DIR", "GIT_CONFIG", "GIT_CONFIG_COUNT",
            "GIT_CONFIG_PARAMETERS", "GIT_DIR", "GIT_GRAFT_FILE", "GIT_IMPLICIT_WORK_TREE", "GIT_INDEX_FILE",
            "GIT_NO_REPLACE_OBJECTS", "GIT_OBJECT_DIRECTORY", "GIT_PREFIX", "GIT_REPLACE_REF_BASE",
            "GIT_SHALLOW_FILE", "GIT_WORK_TREE",
        ]
    }
}
