import PengkiKit

/// A big thing no other screen lists, by the name people know it by.
struct FoundThing: Identifiable, Equatable {
    let thing: LargeThing
    /// The app that keeps it, for an app's data; nil when none is known.
    var app: KeepingApp?
    /// Whether Pengki moved it to the Trash, from where it can come back.
    var isInTrash = false

    var id: LargeThing.ID {
        self.thing.id
    }

    /// An app's or a library's name without its ending, as Finder shows it, a
    /// file's with it, and an app's data by the app.
    var name: String {
        let file = self.thing.path.split(separator: "/").last.map(String.init) ?? self.thing.path
        switch self.thing.kind {
        case .app,
             .library:
            return file.lastIndex(of: ".").map { $0 == file.startIndex ? file : String(file[..<$0]) } ?? file
        case .appData:
            return self.app?.name ?? file
        case .archive,
             .diskImage,
             .file,
             .folder,
             .video,
             .virtualMachine:
            return file
        }
    }
}
