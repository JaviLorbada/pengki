import Darwin
import System
import Testing
@testable import PengkiKit

/// The walk hands over what `FileTree`, which is fts(3), does, leaving out
/// the files and the second time a folder comes.
@Suite("Walking folders by name")
struct FolderTreeTests {
    private let home = FakeHome()

    @Test
    func `hands over the folders and .git entries fts does, in fts's order`() {
        for index in 0..<300 {
            self.home.write("\(self.home.projects)/Many/\(index).swift", "")
            self.home.mkdir("\(self.home.projects)/Many/folder \(index)/Été/build")
        }
        self.home.mkdir("\(self.home.projects)/Repo/.git/objects")
        self.home.write("\(self.home.projects)/Linked/.git", "gitdir: elsewhere\n")
        self.home.symlink("nowhere", at: "\(self.home.projects)/Alias/.git")
        self.home.symlink(self.home.projects, at: "\(self.home.projects)/Alias/back")

        let found = self.expectSameAsFTS(self.home.home)
        #expect(found.count > 900)
    }

    @Test
    func `folders it can't read, list or stat come as fts gives them`() {
        for (name, mode) in [("closed", 0), ("unlisted", 0o300), ("unsearchable", 0o400)] as [(String, mode_t)] {
            self.home.mkdir("\(self.home.projects)/\(name)/build")
            self.home.mkdir("\(self.home.projects)/\(name)/.git")
            unsafe chmod("\(self.home.projects)/\(name)", mode)
        }
        defer {
            for name in ["closed", "unlisted", "unsearchable"] {
                unsafe chmod("\(self.home.projects)/\(name)", 0o755)
            }
        }

        let found = self.expectSameAsFTS(self.home.projects)
        #expect(found.contains { $0.hasSuffix("closed unreadable \(Errno.permissionDenied.rawValue)") })
        #expect(found.contains { $0.hasSuffix("unsearchable/build error \(Errno.permissionDenied.rawValue)") })
    }

    @Test
    func `stops at a path longer than macOS takes, where fts does`() {
        // One name at a time from inside, since no call takes the whole path.
        // `FakeHome` can't remove it either. `TreeRemover` can, since it starts
        // from home, and ten names aren't too long from there.
        let name = String(repeating: "n", count: 100)
        defer { #expect(throws: Never.self) { try TreeRemover().remove(self.home.path(name)) } }
        var folder = unsafe open(self.home.home, O_RDONLY | O_DIRECTORY)
        for _ in 0..<10 {
            unsafe mkdirat(folder, name, 0o755)
            let inner = unsafe openat(folder, name, O_RDONLY | O_DIRECTORY)
            close(folder)
            folder = inner
        }
        close(folder)

        let found = self.expectSameAsFTS(self.home.home)
        #expect(found.contains { $0.hasSuffix(" unreadable \(Errno.fileNameTooLong.rawValue)") })
    }

    @Test
    func `a root that is a symlink, a file or missing is as far as it goes`() {
        self.home.mkdir("\(self.home.projects)/App/build")
        self.home.write(self.home.path("file"), "")
        self.home.symlink(self.home.projects, at: self.home.path("link"))

        for root in ["file", "link", "missing"] {
            #expect(self.expectSameAsFTS(self.home.path(root)).count == 1)
        }
    }

    @Test
    func `skips and stops where it is told`() {
        self.home.mkdir("\(self.home.projects)/A/build/inside")
        self.home.mkdir("\(self.home.projects)/B/build/inside")

        let skipped = self.expectSameAsFTS(self.home.projects) { $0.name == "build" ? .skipChildren : .proceed }
        #expect(skipped.count == 5)
        let stopped = self.expectSameAsFTS(self.home.projects) { $0.name == "build" ? .stop : .proceed }
        #expect(stopped.count == 3)
    }

    /// What the walk hands over, once it is the same as fts's.
    @discardableResult
    private func expectSameAsFTS(
        _ root: String,
        deciding decide: (FileTree.Entry) -> FileTree.Decision = { _ in .proceed },
    ) -> [String] {
        let walks: [any FolderWalking] = [FolderTree(), FileTree()]
        let found = walks.map { walker in
            var lines: [String] = []
            walker.walk(root) { entry in
                let isFolder = [.directory, .unreadable].contains(entry.kind)
                if isFolder || entry.name == ".git" || entry.level == 0 || entry.kind == .error,
                   entry.kind != .directoryPost
                {
                    lines
                        .append(
                            "\(entry.level) \(entry.name) \(entry.path) \(entry.kind) \(entry.error?.rawValue ?? 0)",
                        )
                }
                return decide(entry)
            }
            return lines
        }
        #expect(found[0] == found[1])
        return found[0]
    }
}
