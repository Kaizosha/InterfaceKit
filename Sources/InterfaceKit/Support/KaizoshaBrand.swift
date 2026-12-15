import Foundation

/// Facts about Kaizōsha that every Kaizōsha app repeats.
public enum KaizoshaBrand {
    public static let name = "Kaizōsha"
    /// The three characters beneath the pillars of the mark.
    public static let characters = "改造社"
    public static let tagline = "From Me Comes The Future."
    public static let website = URL(string: "https://kaizosha.org")!
    public static let terms = URL(string: "https://kaizosha.org/terms")!
    public static let privacy = URL(string: "https://kaizosha.org/privacy")!
    public static let contact = URL(string: "https://kaizosha.org/contact")!
    public static let github = URL(string: "https://github.com/Kaizosha")!

    /// Kon, Kaizō Konpaku, who makes Kaizōsha's apps, and where to reach Kon:
    /// pass it as `CreditsContent.contact` for credits Kon signs.
    public static var founder: CreditsContent.Contact {
        CreditsContent.Contact(name: "Kaizō Konpaku", links: [
            .init(
                title: Strings.localized("Email"),
                username: "contact@kaizosha.org",
                url: URL(string: "mailto:contact@kaizosha.org")!,
                systemImage: "envelope"
            ),
            .init(
                title: "GitHub",
                username: "@KaizoKonpaku",
                url: URL(string: "https://github.com/KaizoKonpaku")!,
                systemImage: "chevron.left.forwardslash.chevron.right"
            ),
            .init(
                title: "X",
                username: "@KaizoshaX",
                url: URL(string: "https://x.com/KaizoshaX")!,
                systemImage: "at"
            ),
            .init(
                title: Strings.localized("Website"),
                username: "kaizosha.org",
                url: website,
                systemImage: "globe"
            ),
        ])
    }
}
