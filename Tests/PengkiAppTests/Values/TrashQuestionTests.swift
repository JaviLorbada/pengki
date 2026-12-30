import PengkiKit
import Testing
@testable import PengkiApp

@Suite("The question before a Gradle folder or an emulator goes")
struct TrashQuestionTests {
    private func question(_ folder: String, use: GradleUse = GradleUse(), isAgain: Bool = false) -> TrashQuestion {
        let path = "/Users/someone/.gradle/\(folder)"
        return TrashQuestion(
            entry: AndroidEntry(kind: .gradleCache, path: path, title: "A title", kilobytes: 1_000_000),
            use: .gradle(use),
            isAgain: isAgain,
        )
    }

    @Test
    func `it names the folder and says it can be put back`() {
        let question = self.question("caches")
        #expect(question.title == "Move Gradle's caches folder to the Trash?")
        #expect(question.destination == "You can put it back until you quit Pengki, or a build makes it again.")
        #expect(self.question("caches", isAgain: true).destination.hasPrefix("Something started since you were asked."))
        #expect(question.line.names == "A title")
        #expect(question.line.size == SizeText.of(kilobytes: 1_000_000))
    }

    @Test(arguments: [
        ("caches", .download, nil),
        ("wrapper", .download, nil),
        ("jdks", .download, "set up to download its JDK"),
        ("daemon", .nothing, nil),
        ("init.d", .notMadeAgain, "yours or your team's"),
        ("develocity", .notMadeAgain, "you sign in again"),
        ("enterprise", .notMadeAgain, "you sign in again"),
        ("something-new", .unknown, "can't tell what made this folder"),
    ] as [(String, CleanQuestionLine.Kind, String?)])
    func `each folder says what comes after, and what Gradle doesn't bring back needs care`(
        folder: String,
        after: CleanQuestionLine.Kind,
        caution: String?,
    ) {
        let question = self.question(folder)
        #expect(question.line.kind == after)
        #expect(question.cautions.count == (caution == nil ? 0 : 1))
        #expect(caution.map { question.cautions[0].contains($0) } ?? true)
    }

    @Test
    func `the question and the inspector say plainly what Gradle never makes again`() {
        let never = "Gradle doesn't make these again"
        for folder in ["init.d", "develocity", "enterprise"] {
            let question = self.question(folder)
            #expect(question.line.kind.after == never && question.line.kind.isCaution)
            #expect(question.destination == "You can put it back until you quit Pengki.")
            #expect(AndroidWords.removal(question.entry).contains("\(never)."))
        }
        let unknown = self.question("something-new")
        #expect(unknown.line.kind.after == "May not come back on its own" && unknown.line.kind.isCaution)
        #expect(!AndroidWords.removal(unknown.entry).contains(never))
    }

    @Test
    func `it says what runs, and what it couldn't tell`() {
        #expect(self.question("caches", use: GradleUse(running: [.daemon])).cautions
            == ["Gradle is running. A build in progress may fail."])
        #expect(self.question("caches", use: GradleUse(running: [.androidStudio, .daemon])).cautions
            == ["Gradle and Android Studio are running. A build in progress may fail."])
        #expect(self.question("caches", use: GradleUse(unknown: [.daemon])).cautions
            == ["Pengki couldn't tell whether Gradle is running. A build in progress may fail."])
    }

    @Test(arguments: [
        (GradleUse(running: [.daemon]), GradleUse(), true),
        (GradleUse(running: [.daemon]), GradleUse(unknown: [.daemon]), true),
        (GradleUse(running: [.daemon]), GradleUse(running: [.androidStudio]), false),
        (GradleUse(running: [.daemon]), GradleUse(unknown: [.androidStudio]), false),
        (GradleUse(unknown: [.daemon]), GradleUse(running: [.daemon]), false),
    ])
    func `it covers what it said and no more`(told: GradleUse, now: GradleUse, covers: Bool) {
        #expect(AndroidUse.gradle(told).covers(.gradle(now)) == covers)
    }

    // MARK: Emulators

    private func emulator(_ use: EmulatorUse = EmulatorUse()) -> TrashQuestion {
        let path = "/Users/someone/.android/avd/Pixel_8.avd"
        return TrashQuestion(
            entry: AndroidEntry(kind: .emulator, path: path, title: "Pixel 8", kilobytes: 9_000_000),
            use: .emulator(use),
        )
    }

    @Test
    func `an emulator's says that its apps and data can't be downloaded again`() {
        let question = self.emulator()
        #expect(question.title == "Move the Pixel 8 emulator to the Trash?")
        #expect(question.destination == "You can put it back until you quit Pengki.")
        #expect(question.line.kind.after == "Its apps and data can't be downloaded again")
        #expect(question.line.kind.isCaution && question.line.names == "Pixel 8")
        #expect(question.cautions.isEmpty)
    }

    @Test(arguments: [(true, "It is running"), (nil, "Pengki couldn't tell")] as [(Bool?, String)])
    func `a running emulator is said, with what to do`(isRunning: Bool?, caution: String) {
        let cautions = self.emulator(EmulatorUse(isRunning: isRunning)).cautions
        #expect(cautions.count == 1)
        #expect(cautions[0].hasPrefix(caution) && cautions[0].contains("lose it first to keep it whole."))
    }

    @Test(arguments: [
        (
            "/Volumes/Big/Pixel_8.avd",
            true,
            "starts another emulator, in /Volumes/Big/Pixel_8.avd. That one and the file",
        ),
        ("/Volumes/Big/Pixel_8.avd", false, "a folder that isn't there now, /Volumes/Big/Pixel_8.avd, so it stays."),
        (nil, false, "doesn't say which emulator it starts, so it stays."),
    ] as [(String?, Bool, String)])
    func `a file that leads elsewhere is named`(folder: String?, isThere: Bool, caution: String) {
        let other = OtherEmulatorStart(file: "Pixel_8.ini", folder: folder, isThere: isThere)
        let cautions = self.emulator(EmulatorUse(otherStart: other)).cautions
        #expect(cautions.count == 1)
        #expect(cautions[0].hasPrefix("Pixel_8.ini ") && cautions[0].contains(caution))
    }

    @Test
    func `a file nobody can read is named, and goes too`() {
        let cautions = self.emulator(EmulatorUse(unclearFile: "Pixel_8.ini")).cautions
        #expect(cautions == [
            "Pixel_8.ini is a link or can't be read, so Pengki can't tell which emulator it starts. "
                + "It goes too, but nothing it links to.",
        ])
    }

    @Test
    func `a folder that can't be listed is said`() {
        #expect(self.emulator(EmulatorUse(closedFolder: "~/.android/avd")).cautions == [
            "Pengki can't list ~/.android/avd, so a file by another name that starts this emulator would stay.",
        ])
    }

    @Test(arguments: [
        (false, false, true),
        (false, true, false),
        (false, nil, false),
        (nil, true, false),
        (nil, nil, true),
        (true, true, true),
        (true, nil, true),
    ] as [(Bool?, Bool?, Bool)])
    func `one that started since is asked about again`(told: Bool?, now: Bool?, covers: Bool) {
        let told = AndroidUse.emulator(EmulatorUse(isRunning: told))
        #expect(told.covers(.emulator(EmulatorUse(isRunning: now))) == covers)
    }
}
