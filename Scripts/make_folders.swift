// Fills Scripts/benchmark.sh's fake home: folders of empty files, over a
// million of them. Each kind of folder is made once and the rest are APFS
// clones of it, a whole folder in one call, which takes a fraction of the
// work of making every file.
//
// Usage: swift Scripts/make_folders.swift <templates folder> < list
//   Each line of the list is "<folders> <files> <path>": that many folders, d0
//   on, of that many files, f1 on, in a new folder at the path. Lines are
//   done in order, so one can go inside another's.

import Darwin
import Foundation

struct FolderMaker {
    let templates: String

    /// A folder of folders at `path`, cloned from the template of its kind.
    func make(folders: Int, files: Int, at path: String) throws {
        let template = "\(self.templates)/\(folders)x\(files)"
        if !FileManager.default.fileExists(atPath: template) {
            try self.makeTemplate(template, folders: folders, files: files)
        }
        let parent = URL(filePath: path).deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        try self.clone(template, to: path)
    }

    /// Every file is empty but the first, so each folder has a size.
    private func makeTemplate(_ template: String, folders: Int, files: Int) throws {
        let first = "\(template)/d0"
        try FileManager.default.createDirectory(atPath: first, withIntermediateDirectories: true)
        for file in 1...files {
            try Data((file == 1 ? "x" : "").utf8).write(to: URL(filePath: "\(first)/f\(file)"))
        }
        for folder in 1..<folders {
            try self.clone(first, to: "\(template)/d\(folder)")
        }
    }

    private func clone(_ source: String, to destination: String) throws {
        guard clonefile(source, destination, 0) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO, userInfo: [NSFilePathErrorKey: destination])
        }
    }
}

let maker = FolderMaker(templates: CommandLine.arguments[1])
while let line = readLine() {
    let parts = line.split(separator: " ", maxSplits: 2)
    guard parts.count == 3, let folders = Int(parts[0]), let files = Int(parts[1]), folders > 0, files > 0 else {
        fatalError("not \"<folders> <files> <path>\": \(line)")
    }

    try maker.make(folders: folders, files: files, at: String(parts[2]))
}
