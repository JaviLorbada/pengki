import Foundation
import Testing
@testable import PengkiKit

@Suite("Coding agents and AI tools")
struct AgentScannerTests {
    private func tools(_ mac: FakeMac) async throws -> [AgentTool] {
        let engine = try mac.engine()
        let context = ScanContext(
            config: engine.config,
            policy: engine.policy,
            dependencies: engine.dependencies,
            roots: [],
            measurer: engine.measurer,
            warn: { _ in },
        )
        return await AgentScanner().scan(in: context)
    }

    @Test
    func `lists each tool it finds, the largest first, with its parts and their sizes`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.writeZeros(home.path(".codex/sessions/2026/12/01/rollout.jsonl"), kilobytes: 64)
        home.writeZeros(home.path(".codex/archived_sessions/rollout.jsonl.zst"), kilobytes: 32)
        home.writeZeros(home.path("Library/Caches/Codex/Default/Code Cache/js"), kilobytes: 8)
        home.writeZeros(home.path("Library/Application Support/Claude/vm_bundles/vm.bundle/rootfs.img"), kilobytes: 256)

        let tools = try await self.tools(mac)

        #expect(tools.map(\.name) == ["Claude", "Codex"])
        #expect(tools.map { $0.parts.map(\.kind) } == [[.sandboxImages], [.history, .caches]])
        let codex = try #require(tools.last)
        #expect(codex.parts.first?.paths.count == 2)
        #expect(codex.parts.first?.kilobytes ?? 0 >= 96)
        #expect(codex.kilobytes == codex.parts.reduce(0) { $0 + $1.kilobytes })
    }

    @Test
    func `finds nothing in a home without any of the tools`() async throws {
        #expect(try await self.tools(FakeMac()).isEmpty)
    }

    @Test
    func `keeps out anything the path policy refuses`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.outside("vm_bundles"))
        home.symlink(home.outside("vm_bundles"), at: home.path("Library/Application Support/Claude/vm_bundles"))
        home.fill(home.outside("sessions"))
        home.symlink(home.outside("sessions"), at: home.path(".codex/sessions"))

        #expect(try await self.tools(mac).isEmpty)
    }

    @Test
    func `only a scan that asks for it lists the tools, so the command line never does`() async throws {
        let mac = FakeMac()
        mac.home.writeZeros(mac.home.path(".codex/sessions/rollout.jsonl"), kilobytes: 64)
        let commandLine = try mac.engine()
        #expect(!commandLine.config.includeAgents)
        #expect(await self.listings(commandLine.scan()).isEmpty)

        var config = commandLine.config
        config.includeAgents = true
        let app = try Engine(config: config, tools: mac.tools.tools)
        #expect(await self.listings(app.scan(.interactive)) == [["Codex"]])
    }

    /// The tools each `agents` event of a scan named.
    private func listings(_ events: AsyncStream<ScanEvent>) async -> [[String]] {
        var listings: [[String]] = []
        for await event in events {
            if case let .agents(tools) = event {
                listings.append(tools.map(\.name))
            }
        }
        return listings
    }

    @Test
    func `gives each folder to one tool and one part, none inside another, so nothing counts twice`() {
        let folders = AgentCatalog().tools.values.flatMap { $0.values.joined() }
        #expect(Set(folders).count == folders.count)
        #expect(!folders.contains { folder in
            folders.contains { folder.hasPrefix("\($0)/") }
        })
    }
}
