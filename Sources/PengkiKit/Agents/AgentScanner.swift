/// The coding agents and AI tools the catalog knows, each with what it keeps,
/// part by part, the largest first. Listed, never deleted.
///
/// Built like the item scanners: every folder passes the path policy and is
/// measured with the context's measurer, so a clean step can take these
/// paths later.
struct AgentScanner: ListingScanner {
    func scan(in context: ScanContext) async -> [AgentTool] {
        let interval = context.signposts.agents()
        defer {
            interval.end()
        }

        let found = AgentCatalog().tools.compactMap { name, folders in
            let parts = AgentPart.Kind.allCases.compactMap { kind in
                let paths = context.existing((folders[kind] ?? []).map { "\(context.home)/\($0)" })
                return paths.isEmpty ? nil : AgentPart(kind: kind, paths: paths, kilobytes: 0)
            }
            return parts.isEmpty ? nil : AgentTool(name: name, parts: parts)
        }

        // One measuring pass over everything, so the context can measure
        // several folders at once.
        let paths = found.flatMap(\.parts).flatMap(\.paths)
        let measured = await context.measure(paths) { _ in }
        let sizes = Dictionary(zip(paths, measured.map(\.kilobytes))) { first, _ in
            first
        }
        return found
            .map { self.measured($0, sizes: sizes) }
            .sorted { $0.kilobytes != $1.kilobytes ? $0.kilobytes > $1.kilobytes : $0.name < $1.name }
    }

    /// `tool` with each part's size from `sizes`, the largest part first.
    private func measured(_ tool: AgentTool, sizes: [String: Int64]) -> AgentTool {
        let parts = tool.parts.map { part in
            AgentPart(kind: part.kind, paths: part.paths, kilobytes: part.paths.reduce(0) { $0 + (sizes[$1] ?? 0) })
        }
        return AgentTool(name: tool.name, parts: parts.sorted { $0.kilobytes > $1.kilobytes })
    }
}
