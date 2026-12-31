/// The text report, byte for byte what `bin/devclean` prints, in the style
/// the terminal takes and in the words of the command it runs as. Every
/// method returns whole lines, each ending in a newline.
///
/// Widths count bytes, as `printf` does under `LC_ALL=C`.
public struct Report: Sendable {
    /// Whether the dim lines are dimmed.
    private let style: ReportStyle
    /// `pengki` or the original script, whose report differs in places.
    private let command: CommandName

    public let scanning = "Scanning developer caches. Big ones can take a minute...\n"

    private let separator = "------------------------------------------------------------------"

    public init(style: ReportStyle, command: CommandName) {
        self.style = style
        self.command = command
    }

    /// Which project folders get searched and which don't exist, then a blank line.
    public func projectFolders(_ folders: ProjectFolders) -> String {
        let found = folders.found.joined(separator: ", ")
        let missing = folders.missing.joined(separator: ", ")
        let outside = folders.outside.joined(separator: ", ")

        var details: String = if found.isEmpty {
            missing.isEmpty ? "" : "looked for \(missing)"
        } else {
            missing.isEmpty ? "" : "not found: \(missing)"
        }
        if !outside.isEmpty {
            details = (details.isEmpty ? "" : "\(details); ") + "outside your home folder, skipped: \(outside)"
        }
        let suffix = details.isEmpty ? "" : " (\(details))"

        if found.isEmpty {
            return "Project folders: none found\(suffix).\n"
                + "Use --projects or \(self.command.variable("PROJECT_DIRS")) to say where your code lives.\n\n"
        }
        return "Project folders: \(found)\(suffix)\n\n"
    }

    /// An item's row, the dim line saying where it looks, and for DerivedData
    /// the breakdown. As `pengki`, an item that couldn't be measured says
    /// unknown, where the script says none.
    public func row(_ result: ItemResult) -> String {
        let size = if result.isEmpty {
            !result.sizeKnown && self.command == .product ? "unknown" : "none"
        } else {
            SizeText.of(kilobytes: result.kilobytes)
        }
        var text = "  \(self.left(result.item.rawValue, 16)) \(self.left(result.label, 38)) \(self.right(size, 10))\n"
        text += "  \(self.left("", 16)) \(self.style.dim)\(result.location)\(self.style.reset)\n"
        if let breakdown = result.derivedData, !result.isEmpty {
            text += self.derivedData(breakdown)
        }
        return text
    }

    /// The shared caches first, then the five biggest project folders and a
    /// summary of the rest.
    public func derivedData(_ breakdown: DerivedDataBreakdown) -> String {
        let indent = String(repeating: " ", count: 21)
        func part(_ name: String, _ kilobytes: Int64) -> String {
            "\(indent)\(self.left(name, 38)) \(self.right(SizeText.of(kilobytes: kilobytes), 8))\n"
        }

        var text = ""
        if breakdown.compilationCacheKilobytes > 0 {
            text += part("Compilation cache, all projects", breakdown.compilationCacheKilobytes)
        }
        if breakdown.moduleCacheKilobytes > 0 {
            text += part("Module cache, all projects", breakdown.moduleCacheKilobytes)
        }
        for project in breakdown.projects.prefix(5) {
            text += "\(indent)\(self.left(project.name.prefixBytes(21), 21)) \(self.left(project.statusText, 16)) "
                + "\(self.right(SizeText.of(kilobytes: project.kilobytes), 8))\n"
        }
        let rest = breakdown.projects.dropFirst(5)
        let restKilobytes = rest.reduce(0) { $0 + $1.kilobytes }
        if rest.count > 1 {
            text += part("\(rest.count) more projects", restKilobytes)
        } else if rest.count == 1 {
            text += part("1 more project", restKilobytes)
        }
        if breakdown.otherKilobytes > 0 {
            text += part("Other", breakdown.otherKilobytes)
        }
        text += "  \(self.left("", 16)) \(self.style.dim)Each part comes back as you build; projects you no longer "
            + "build stay gone.\(self.style.reset)\n"
        return text
    }

    /// The separator, Total, Free space now, and a blank line.
    /// - Parameter totalKilobytes: nil when nothing was found.
    public func summary(totalKilobytes: Int64?, freeBytes: Int64) -> String {
        "  \(self.separator)\n"
            + "  \(self.left("Total", 55)) "
            + "\(self.right(totalKilobytes.map { SizeText.of(kilobytes: $0) } ?? "none", 10))\n"
            + "  \(self.left("Free space now", 55)) \(self.right(SizeText.of(bytes: freeBytes), 10))\n"
            + "\n"
    }

    /// Installed Xcodes and simulator runtimes, which the tool never deletes.
    public func extras(_ extras: Extras, staleDays: Int, policy: PathPolicy) -> String {
        var text = "Also worth a look. \(self.command.name) never deletes these:\n\n"

        text += "Xcode versions\n"
        for xcode in extras.xcodes {
            text += "  \(self.left(xcode.title, 24)) \(self.right(SizeText.of(kilobytes: xcode.kilobytes), 10))   "
                + "\(xcode.note)\n"
            text += "    \(self.style.dim)\(policy.tilde(xcode.path))\(self.style.reset)\n"
        }
        if extras.xcodes.isEmpty {
            text += "  None found.\n"
        } else if extras.xcodes.count > 1 {
            text += "  Each Xcode keeps its own compilation cache in DerivedData. To remove\n"
            text += "  one you no longer need, quit it and move it to the Trash.\n"
        }
        text += "\n"

        text += "Simulator runtimes\n"
        var flagged = 0
        for runtime in extras.runtimes {
            text += "  \(self.left(runtime.title, 24)) \(self.right(SizeText.of(kilobytes: runtime.kilobytes), 10))   "
                + "\(runtime.note)\n"
            if let reason = runtime.flagReason(staleDays: staleDays) {
                flagged += 1
                text += "    \(self.style.dim)\(reason). Remove with: \(runtime.removalCommand)\(self.style.reset)\n"
            }
        }
        if extras.runtimes.isEmpty {
            text += "  None found.\n"
        } else if flagged == 0 {
            text += "  None look unused. To remove one anyway: Xcode > Settings > Components.\n"
        }
        text += "\n"
        // Never under the original script's name, whose report has no such section.
        if self.command == .product {
            text += self.worktrees(extras.worktrees, policy: policy)
        }
        return text
    }

    /// The git worktrees of the repositories in the project folders, with the
    /// command that removes each one with nothing in it to lose.
    private func worktrees(_ worktrees: [GitWorktree], policy: PathPolicy) -> String {
        var text = "Git worktrees\n"
        for worktree in worktrees {
            text += "  \(self.left(worktree.name, 24)) \(self.right(SizeText.of(kilobytes: worktree.kilobytes), 10))   "
                + "\(worktree.note)\n"
            if let loss = worktree.wouldLose {
                let app = worktree.mountedDisks == []
                    ? "The app can move it to the Trash."
                    : "The app can remove it once no disk is mounted in it."
                text += "    \(self.style.dim)\(loss). \(app)\(self.style.reset)\n"
            } else {
                text += "    \(self.style.dim)Nothing to lose. Remove with: "
                    + "\(worktree.removalCommand(policy: policy))\(self.style.reset)\n"
            }
        }
        if worktrees.isEmpty {
            text += "  None found. Worktrees show through their repositories in the project folders;\n"
                + "  to add a folder where a tool keeps its worktrees, use --projects.\n"
        }
        text += "\n"
        return text
    }

    /// The last line of a report that deleted nothing.
    public func closing(foundAnything: Bool) -> String {
        foundAnything
            ? "Nothing deleted. Run '\(self.command.name) --run' to delete the caches in the first list.\n"
            : "Nothing to clean.\n"
    }

    /// Why `--run` deletes nothing without a terminal to ask in. It doesn't
    /// name `--yes`, as the bash script does: a coding agent runs without a
    /// terminal, and would take that as the next step. With a
    /// `developmentNote`, `--yes` confirms nothing, so neither names it.
    func noOneToAsk(developmentNote: String?) -> String {
        guard self.command == .product || developmentNote != nil else {
            return "Not deleting without confirmation. Add --yes to confirm."
        }

        let reason = "Not deleting: there is no one here to ask. Run \(self.command.name) --run in a terminal, "
            + "where it asks first."
        return [developmentNote, reason].compactMap(\.self).joined(separator: " ")
    }

    public func confirmation(totalKilobytes: Int64) -> String {
        "Delete \(SizeText.of(kilobytes: totalKilobytes))? [y/N] "
    }

    /// Why `--run` deletes nothing while `app` is open.
    func quitFirst(_ app: DeveloperApp) -> String {
        "Quit \(app.rawValue) first, then run \(self.command.name) --run again."
    }

    public func deleting(_ result: ItemResult) -> String {
        "  Deleting \(result.label)...\n"
    }

    /// - Parameters: free space before and after, in bytes.
    public func done(freeBefore: Int64, freeAfter: Int64) -> String {
        "\nDone. Free space: \(SizeText.of(bytes: freeBefore)) -> \(SizeText.of(bytes: freeAfter))\n"
    }

    // MARK: Padding

    /// `%-Ns`
    private func left(_ text: String, _ width: Int) -> String {
        let count = text.utf8.count
        return count >= width ? text : text + String(repeating: " ", count: width - count)
    }

    /// `%Ns`
    private func right(_ text: String, _ width: Int) -> String {
        let count = text.utf8.count
        return count >= width ? text : String(repeating: " ", count: width - count) + text
    }
}
