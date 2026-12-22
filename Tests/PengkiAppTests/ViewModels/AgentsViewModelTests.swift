import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Coding agents screen")
struct AgentsViewModelTests {
    private let window = FakeNavigation()
    private let listings = FakeListings()
    private let atlas = AgentTool(name: "Atlas", parts: [
        AgentPart(kind: .history, paths: ["/h/.atlas/sessions"], kilobytes: 3_000_000),
        AgentPart(kind: .caches, paths: ["/h/.atlas/cache", "/h/Library/Caches/atlas"], kilobytes: 200_000),
    ])
    private let orbit = AgentTool(name: "Orbit", parts: [
        AgentPart(kind: .sandboxImages, paths: ["/h/.orbit/vm"], kilobytes: 9_000_000),
    ])

    private var agents: AgentsViewModel {
        self.listings.agents = [self.orbit, self.atlas]
        return AgentsViewModel(window: self.window, scan: self.listings)
    }

    @Test
    func `shows the tool the sidebar picked, and its largest part until another is picked`() {
        let model = self.agents
        self.window.show(.agentTool("Atlas"))
        #expect(model.tool == self.atlas)
        #expect(model.current?.kind == .history)
        model.select(self.atlas.parts[1])
        #expect(model.current?.kind == .caches)
    }

    @Test
    func `the arrows move through the tool's parts, stopping at either end`() {
        let model = self.agents
        self.window.show(.agentTool("Atlas"))
        #expect(model.select(.down) == .caches)
        #expect(model.select(.down) == .caches)
        #expect(model.select(.up) == .history)
        #expect(model.select(.up) == .history)
        self.window.show(.agentTool("Gone"))
        #expect(model.select(.down) == nil)
    }

    @Test
    func `each tool keeps its own selection`() {
        let model = self.agents
        self.window.show(.agentTool("Atlas"))
        model.select(self.atlas.parts[1])
        self.window.show(.agentTool("Orbit"))
        #expect(model.current?.kind == .sandboxImages)
        self.window.show(.agentTool("Atlas"))
        #expect(model.current?.kind == .caches)
    }

    @Test
    func `says what the tool keeps, that the scan is listing, or that the tool is gone`() {
        let model = self.agents
        self.window.show(.agentTool("Atlas"))
        #expect(model.subtitle == "3.3 GB of history and caches. Pengki only lists them.")
        self.window.show(.agentTool("Gone"))
        #expect(model.tool == nil)
        #expect(model.subtitle == "Not found in the last scan.")
        self.listings.agents = nil
        self.listings.isLoadingAgents = true
        #expect(model.subtitle == "Listing…")
    }
}
