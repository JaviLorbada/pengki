/// The coding agents and AI tools Pengki looks for: each one's name, and the
/// folders, from the home folder, where it keeps each part. Adding a tool is
/// one more entry. A folder belongs to one tool and one part, and none sits
/// inside another, so nothing counts twice.
///
/// Never listed, so never cleaned: settings, sign-ins, memory files, a
/// tool's database, browser profiles. `docs/coding-agents.md` says the same
/// for people.
struct AgentCatalog {
    var tools: [String: [AgentPart.Kind: [String]]] {
        [
            "Codex": [
                .history: [".codex/sessions", ".codex/archived_sessions"],
                .caches: [".codex/cache", "Library/Caches/com.openai.codex"]
                    + self.webCaches(in: "Library/Application Support/Codex")
                    + self.webCaches(in: "Library/Caches/Codex/Default"),
            ],
            "Claude": [
                .caches: ["Library/Caches/com.anthropic.claudefordesktop"]
                    + ["Library/Caches/com.anthropic.claudefordesktop.ShipIt"]
                    + self.webCaches(in: "Library/Application Support/Claude"),
                .sandboxImages: ["Library/Application Support/Claude/vm_bundles"],
            ],
        ]
    }

    /// The caches an app built on a web engine keeps in `folder`, which it
    /// fills again as it runs.
    private func webCaches(in folder: String) -> [String] {
        ["Cache", "Code Cache", "GPUCache", "DawnGraphiteCache", "DawnWebGPUCache", "GraphiteDawnCache"].map {
            "\(folder)/\($0)"
        }
    }
}
