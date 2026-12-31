extension CommandLineToolViewModel {
    /// Links into the folders of `home`, unless a test hands in its own links.
    convenience init(home: String, toolLink: (any AppLinking)?, skillLinks: (any SkillLinking)?) {
        self.init(
            toolLink: toolLink ?? AppLink(.tool, home: home),
            skillLinks: skillLinks ?? AgentSkillLinks(home: home),
        )
    }
}
