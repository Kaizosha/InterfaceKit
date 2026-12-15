import Foundation

/// What the Credits sheet says beneath the Kaizōsha mark.
public struct CreditsContent: Sendable, Equatable {
    /// The serif title, for example "Made by Kaizōsha."
    public var title: String
    /// Justified monospaced paragraphs. Wrap words in `**` for bold and `*` for italic.
    public var paragraphs: [String]
    /// A name signed beneath the paragraphs in a handwritten script, for credits
    /// written by one person. It writes itself in the first time it comes into view.
    public var signature: String?
    /// A short line at the foot of the sheet, beneath everything else, such as a
    /// motto. Write it in sentence case; the kit sets it in spaced capitals.
    public var footer: String?
    /// Where to reach the people and companies the credits name. Wherever one's
    /// name appears in the paragraphs it is underlined, and tapping it opens a
    /// popover of its links, each with its username beneath.
    public var contacts: [Contact]
    /// The first of `contacts`, for credits that name one person.
    public var contact: Contact? {
        get { contacts.first }
        set { contacts = newValue.map { [$0] } ?? [] }
    }

    public init(
        title: String,
        paragraphs: [String],
        signature: String? = nil,
        footer: String? = nil,
        contact: Contact? = nil
    ) {
        self.title = title
        self.paragraphs = paragraphs
        self.signature = signature
        self.footer = footer
        contacts = contact.map { [$0] } ?? []
    }

    /// The credits every Kaizōsha app shows: a letter from Kon under "Made by
    /// Kaizōsha.", signed in Kon's hand above the motto. Kon's name and
    /// Kaizōsha's each open their own accounts. The app writes the letter; the rest is the same everywhere.
    ///
    /// ```swift
    /// CreditsContent.madeByKaizosha(paragraphs: [
    ///     "Hi, I’m kon (Kaizō Konpaku). I make **MyApp** on my own at **Kaizōsha**.",
    ///     "What the app is for, in a sentence or two.",
    /// ])
    /// ```
    public static func madeByKaizosha(paragraphs: [String]) -> CreditsContent {
        var credits = CreditsContent(
            title: Strings.localized("Made by Kaizōsha."),
            paragraphs: paragraphs,
            // A name and a motto, the same in every language.
            signature: "kon",
            footer: "From me comes the future"
        )
        credits.contacts = [KaizoshaBrand.founder, KaizoshaBrand.company]
        return credits
    }

    /// A person's name and the places they can be reached.
    public struct Contact: Sendable, Equatable {
        /// One way to reach them: a title such as "GitHub", the username they
        /// go by there, and where tapping it goes.
        public struct Link: Sendable, Equatable {
            public var title: String
            public var username: String
            public var url: URL
            /// An SF Symbol shown beside the title.
            public var systemImage: String

            public init(title: String, username: String, url: URL, systemImage: String) {
                self.title = title
                self.username = username
                self.url = url
                self.systemImage = systemImage
            }
        }

        /// The name as the paragraphs spell it, for example "Kaizō Konpaku".
        public var name: String
        public var links: [Link]

        public init(name: String, links: [Link]) {
            self.name = name
            self.links = links
        }
    }
}

/// The questions and answers shown in How to Use.
public struct HelpContent: Sendable, Equatable {
    public struct Topic: Sendable, Equatable, Identifiable {
        /// Stable across launches; also used in accessibility identifiers.
        public var id: String
        public var question: String
        public var answer: String

        public init(id: String, question: String, answer: String) {
            self.id = id
            self.question = question
            self.answer = answer
        }
    }

    public struct Section: Sendable, Equatable {
        public var title: String
        public var topics: [Topic]

        public init(title: String, topics: [Topic]) {
            self.title = title
            self.topics = topics
        }
    }

    /// The navigation title, for example "How to Use".
    public var title: String
    /// The placeholder in the search field, for example "Search Help".
    public var searchPrompt: String
    public var sections: [Section]
    /// Topics that are open when the sheet appears.
    public var expandedTopicIDs: Set<String>

    public init(title: String, searchPrompt: String, sections: [Section], expandedTopicIDs: Set<String> = []) {
        self.title = title
        self.searchPrompt = searchPrompt
        self.sections = sections
        self.expandedTopicIDs = expandedTopicIDs
    }
}

/// What each release added, shown in App Version.
public struct VersionContent: Sendable, Equatable {
    public struct Feature: Sendable, Equatable, Identifiable {
        /// Stable across launches; also used in accessibility identifiers.
        public var id: String
        public var title: String
        public var detail: String

        public init(id: String, title: String, detail: String) {
            self.id = id
            self.title = title
            self.detail = detail
        }
    }

    public struct Section: Sendable, Equatable {
        public var title: String
        public var features: [Feature]

        public init(title: String, features: [Feature]) {
            self.title = title
            self.features = features
        }
    }

    public struct Release: Sendable, Equatable, Identifiable {
        /// The marketing version, for example "1.0". Shown as "v1.0".
        public var version: String
        public var sections: [Section]

        public var id: String { version }
        public var title: String { "v\(version)" }

        public init(version: String, sections: [Section]) {
            self.version = version
            self.sections = sections
        }
    }

    /// The line beneath the version, for example "What’s New in InterfaceKit".
    public var subtitle: String
    /// The heading of the menu that switches releases, for example "App Version".
    public var menuTitle: String
    /// The placeholder in the search field, for example "Search What’s New".
    public var searchPrompt: String
    /// Newest first. The first release is shown when the sheet appears.
    public var releases: [Release]
    /// Features that are open when the sheet appears.
    public var expandedFeatureIDs: Set<String>

    public init(
        subtitle: String,
        menuTitle: String,
        searchPrompt: String,
        releases: [Release],
        expandedFeatureIDs: Set<String> = []
    ) {
        self.subtitle = subtitle
        self.menuTitle = menuTitle
        self.searchPrompt = searchPrompt
        self.releases = releases
        self.expandedFeatureIDs = expandedFeatureIDs
    }
}
