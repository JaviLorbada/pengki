import Testing
@testable import PengkiKit

@Suite("What a big thing is")
struct LargeThingKindTests {
    @Test(arguments: [
        ("Trip.MOV", LargeThingKind.video), ("Kite.dmg", .diskImage), ("Photos.zip", .archive),
        ("old.tar.gz", .archive),
        ("disk.qcow2", .virtualMachine), ("Docker.raw", .virtualMachine), ("survey", .file), ("notes.txt", .file),
        (".hidden", .file),
    ])
    func `a file is what its extension says`(_ name: String, _ kind: LargeThingKind) {
        #expect(LargeThingKind(file: name) == kind)
    }

    @Test(arguments: [
        ("Atlas.app", LargeThingKind.app), ("Family.photoslibrary", .library), ("Trip.fcpbundle", .library),
        ("Work.utm", .virtualMachine), ("Backup.sparsebundle", .diskImage), ("Atlas", nil), ("atlas.io", nil),
        ("v1.2", nil),
    ])
    func `a folder macOS shows as one file isn't opened up`(_ name: String, _ kind: LargeThingKind?) {
        #expect(LargeThingKind(package: name) == kind)
    }
}
