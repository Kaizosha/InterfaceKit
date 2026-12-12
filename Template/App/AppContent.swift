import KaizoshaInterfaceKit
import UIKit

/// Every word the app shows. The kit lays them out; write them here.
@MainActor
enum AppContent {
    static let name = "{{NAME}}"

    // MARK: Start

    static let start = StartContent(
        headline: ["{{NAME}}", "Says What", "It Does."],
        subtitle: "one line, in lowercase, about what {{NAME}} is for",
        primaryAction: .init(symbol: "questionmark.circle", title: "How to Use"),
        secondaryAction: .init(symbol: "pencil.and.outline", title: "Preferences"),
        byline: "\(name) by",
        agreement: "By using \(name), you agree to:",
        terms: .init(title: "Terms of Service", url: terms),
        privacy: .init(title: "Privacy Policy", url: privacy)
    )

    /// The app's own pages. Until it has them, Kaizōsha's.
    static let terms = KaizoshaBrand.terms
    static let privacy = KaizoshaBrand.privacy

    // MARK: Preferences

    static func preferences() -> PreferencesContent {
        PreferencesContent(
            title: "Preferences",
            sections: [
                .appearance(footer: "Use your device’s appearance, or keep \(name) light or dark."),
                // Haptics appears here on iPhone only; System Settings is always there.
                .system(hapticsNote: "Choose where \(name) uses haptic feedback. These choices stay on this device."),
                .init(title: "Get Help", rows: [
                    .help(help),
                ]),
                .init(title: "About", rows: [
                    .version(title: "App Version", content: version),
                    .webPage(title: "Terms of Service", url: terms, identifier: "preferences.terms"),
                    .webPage(title: "Privacy Policy", url: privacy, identifier: "preferences.privacy"),
                ]),
            ],
            credits: credits
        )
    }

    // MARK: How to Use

    static let help = HelpContent(
        title: "How to Use",
        searchPrompt: "Search Help",
        sections: [
            .init(title: "Getting Started", topics: [
                .init(
                    id: "start",
                    question: "How do I start?",
                    answer: "Say how to take the first step in \(name)."
                ),
            ]),
            .init(title: "Kaizōsha", topics: [
                .init(
                    id: "contact",
                    question: "How do I reach Kaizōsha?",
                    answer: "Write to support@kaizosha.org for help. Include your device, the app version and what happened."
                ),
            ]),
        ],
        expandedTopicIDs: ["start"]
    )

    // MARK: App Version

    static let version = VersionContent(
        subtitle: "What’s New in \(name)",
        menuTitle: "App Version",
        searchPrompt: "Search What’s New",
        releases: [
            .init(version: "1.0", sections: [
                .init(title: "First Release", features: [
                    .init(id: "first", title: "\(name)", detail: "Say what the first release does."),
                ]),
            ]),
        ]
    )

    // MARK: Credits

    static let credits = CreditsContent(
        title: "Made by Kaizōsha.",
        paragraphs: [
            "**Kaizōsha** is a software company. We design and build useful software products for web and mobile platforms, including *open-source* tools.",
        ]
    )
}
