import Foundation

/// Which rows a tree of big folders and files makes. A folder gives way to
/// what is in it when a few big things there explain its size; one filled
/// evenly, by many things or by small ones, is the row itself. An app's own
/// folder is one row, however deep its data goes: people know the app, not
/// its insides.
struct LargeThingsChoice {
    let places: LargeThingsPlaces
    /// How much of a folder a few of its insides must take to stand for it.
    private let share = 0.8
    /// How many a few are.
    private let few = 4

    /// The rows for `node`, no one inside another.
    func things(in node: SizedNode) -> [LargeThing] {
        guard node.isFolder else {
            return [self.thing(node, LargeThingKind(file: node.name))]
        }

        if self.places.libraries.contains(node.path) {
            return [self.thing(node, .library)]
        }
        if let kind = LargeThingKind(package: node.name) {
            return [self.thing(node, kind)]
        }
        if self.places.isPlace(node.path) {
            return node.children.flatMap(self.things)
        }

        let inside = self.insides(of: node)
        return inside.isEmpty ? [self.thing(node, self.places.isAppData(node.path) ? .appData : .folder)] : inside
    }

    /// The rows that stand for `folder`; none when it is one itself.
    private func insides(of folder: SizedNode) -> [LargeThing] {
        // A repository whose history is big is one thing: the history isn't for anyone to remove.
        guard !folder.children.contains(where: { $0.name == ".git" }) else {
            return []
        }

        let largest = folder.children.sorted { $0.blocks > $1.blocks }.prefix(self.few)
        guard Double(largest.map(\.blocks).reduce(0, +)) >= Double(folder.blocks) * self.share,
              // A name a program made up says nothing to anyone.
              !largest.contains(where: { $0.isFolder && $0.name.isMachineName })
        else {
            return []
        }

        let things = folder.children.flatMap(self.things)
        // Of an app's data only what has a name of its own, such as a virtual machine.
        guard !self.places.isAppData(folder.path) || things
            .allSatisfy({ ![.appData, .folder, .file].contains($0.kind) })
        else {
            return []
        }

        return things
    }

    private func thing(_ node: SizedNode, _ kind: LargeThingKind) -> LargeThing {
        LargeThing(
            path: node.path,
            kind: kind,
            kilobytes: node.kilobytes,
            leavesOut: node.leavesOut,
            lastModified: node.newest == .min ? nil : Date(timeIntervalSince1970: TimeInterval(node.newest)),
        )
    }
}
