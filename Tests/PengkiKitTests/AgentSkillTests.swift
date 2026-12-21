import Foundation
import Testing
@testable import PengkiKit

@Suite("The coding agents' skill")
struct AgentSkillTests {
    private let text: String

    init() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        self.text = try String(contentsOf: root.appending(path: "skills/pengki/SKILL.md"), encoding: .utf8)
    }

    /// The commands the skill lets an agent run without asking the person.
    private var allowed: [String] {
        self.text.matches(of: /Bash\((.+?)\)/).map { String($0.1) }
    }

    @Test
    func `lets an agent run the JSON report, exactly as written, and nothing else`() {
        #expect(self.allowed == ["pengki --json", "pengki --json --skip device-installs"])
        for command in self.allowed {
            let arguments = command.split(separator: " ").dropFirst().map(String.init)
            guard case let .options(options) = CommandLineOptions.check(arguments, command: .product) else {
                Issue.record("the tool doesn't take \(command)")
                continue
            }

            #expect(options.json && !options.run)
            #expect(throws: Never.self) { try ScanConfig.parseSkip(options.skip ?? "") }
        }
    }

    @Test
    func `the command it says to run is one an agent may`() throws {
        let block = try #require(self.text.firstMatch(of: /```bash\n(.+)\n```/))
        #expect(self.allowed.contains(String(block.1)))
    }

    @Test
    func `names only fields the report has`() throws {
        let folder = "/a"
        let report = try JSONReport(
            projectFolders: JSONReport.Projects(searched: [], missing: [], outsideHome: []),
            results: [ItemResult(
                item: .npmCache,
                paths: [folder],
                kilobytes: 1,
                location: "",
                folderKilobytes: [folder: 1],
            )],
            freeBytes: 0,
            warnings: [],
        ).text()
        let reading = try #require(self.text.split(separator: "## ").first { $0.hasPrefix("Read the answer") })
        let fields = Set(reading.matches(of: /`([a-z]+[A-Za-z]*)`/).map { String($0.1) }).subtracting(["pengki"])
        #expect(fields.count == 10)
        for field in fields {
            #expect(report.contains("\"\(field)\" :"), "\(field)")
        }
    }
}
