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
    /// pass it in `CreditsContent.contacts` for credits Kon signs.
    public static var founder: CreditsContent.Contact {
        CreditsContent.Contact(name: "Kaizō Konpaku", links: [
            email("kon@kaizosha.org"),
            site("kon.kaizosha.org"),
            x("kaizookonpaku"),
            link("Instagram", "kaizookonpaku", "https://instagram.com/kaizookonpaku", "camera"),
            link("Threads", "kaizookonpaku", "https://threads.com/@kaizookonpaku", "at"),
            link("TikTok", "kaizookonpaku", "https://tiktok.com/@kaizookonpaku", "music.note"),
            link("YouTube", "kaizookonpaku", "https://youtube.com/@kaizookonpaku", "play.rectangle"),
            gitHub("KaizoKonpaku"),
        ])
    }

    /// Kaizōsha itself, and where to reach it: pass it in
    /// `CreditsContent.contacts` beside `founder`.
    public static var company: CreditsContent.Contact {
        CreditsContent.Contact(name: name, links: [
            email("contact@kaizosha.org"),
            site("kaizosha.org"),
            x("KaizoshaX"),
            gitHub("Kaizosha"),
        ])
    }

    private static func email(_ address: String) -> CreditsContent.Contact.Link {
        .init(title: Strings.localized("Email"), username: address,
              url: URL(string: "mailto:\(address)")!, systemImage: "envelope")
    }

    private static func site(_ host: String) -> CreditsContent.Contact.Link {
        .init(title: Strings.localized("Website"), username: host,
              url: URL(string: "https://\(host)")!, systemImage: "globe")
    }

    private static func x(_ username: String) -> CreditsContent.Contact.Link {
        link("X", username, "https://x.com/\(username)", "bubble.left")
    }

    private static func gitHub(_ username: String) -> CreditsContent.Contact.Link {
        link("GitHub", username, "https://github.com/\(username)", "chevron.left.forwardslash.chevron.right")
    }

    private static func link(
        _ title: String, _ username: String, _ address: String, _ systemImage: String
    ) -> CreditsContent.Contact.Link {
        .init(title: title, username: "@\(username)", url: URL(string: address)!, systemImage: systemImage)
    }
}
