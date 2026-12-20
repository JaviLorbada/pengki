import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Coding agents' words")
struct AgentCopyTests {
    @Test
    func `every part has a title and a symbol`() {
        for kind in AgentPart.Kind.allCases {
            #expect(!kind.title.isEmpty)
            #expect(!kind.symbol.isEmpty)
        }
        #expect(AgentPart.Kind.sandboxImages.title == "Sandbox images")
    }

    @Test
    func `a tool's summary names its size and its parts, largest first`() {
        let tool = AgentTool(name: "Atlas", parts: [
            AgentPart(kind: .sandboxImages, paths: [], kilobytes: 2_000_000),
            AgentPart(kind: .history, paths: [], kilobytes: 1_000_000),
            AgentPart(kind: .caches, paths: [], kilobytes: 1000),
        ])
        #expect(tool.summary == "3.1 GB of sandbox images, history and caches")
    }
}
