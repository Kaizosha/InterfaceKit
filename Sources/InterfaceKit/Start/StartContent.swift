import Foundation

/// Everything the Start sheet says. The kit supplies the layout and motion;
/// the app supplies the words, symbols and links.
public struct StartContent: Sendable {
    /// One of the two actions beneath the headline.
    public struct Action: Sendable, Equatable {
        /// An SF Symbol name.
        public var symbol: String
        public var title: String
        /// A state VoiceOver reads after the title, for example "Ready on this device".
        public var value: String?

        public init(symbol: String, title: String, value: String? = nil) {
            self.symbol = symbol
            self.title = title
            self.value = value
        }
    }

    /// Underlined words that open a web page inside the app.
    public struct Link: Sendable, Equatable {
        public var title: String
        public var url: URL

        public init(title: String, url: URL) {
            self.title = title
            self.url = url
        }
    }

    /// The large serif headline, one entry for each line.
    public var headline: [String]
    /// The monospaced line beneath the headline.
    public var subtitle: String
    /// The wide action. It shows its symbol and its title.
    public var primaryAction: Action
    /// The square action. It shows only its symbol until text is very large;
    /// its title is always what VoiceOver reads.
    public var secondaryAction: Action
    /// The words before the studio link, for example "InterfaceKit by".
    public var byline: String
    public var studio: Link
    /// The line above the legal links, for example "By using InterfaceKit, you agree to:".
    public var agreement: String
    public var terms: Link
    /// The word between the two legal links.
    public var conjunction: String
    public var privacy: Link

    public init(
        headline: [String],
        subtitle: String,
        primaryAction: Action,
        secondaryAction: Action,
        byline: String,
        studio: Link = Link(title: KaizoshaBrand.name, url: KaizoshaBrand.website),
        agreement: String,
        terms: Link,
        conjunction: String = "and",
        privacy: Link
    ) {
        self.headline = headline
        self.subtitle = subtitle
        self.primaryAction = primaryAction
        self.secondaryAction = secondaryAction
        self.byline = byline
        self.studio = studio
        self.agreement = agreement
        self.terms = terms
        self.conjunction = conjunction
        self.privacy = privacy
    }
}

/// What plays before the Start sheet rises, and again each time it is dismissed.
public enum LaunchOpening: Sendable, Equatable {
    /// Two arrows travel in from opposite corners and meet, with a rising haptic.
    /// - Parameter accessibilityLabel: What VoiceOver says while the arrows play.
    case arrows(accessibilityLabel: String)
    /// Two quotation marks circle in, land as a pair and beat twice, with a tap
    /// at each beat. For an app about speech.
    /// - Parameter accessibilityLabel: What VoiceOver says while the marks play.
    case quotation(accessibilityLabel: String)
    /// The Kaizōsha mark travels from below the window, through the middle and
    /// on up into the camera or Dynamic Island in one smooth journey, slowing as
    /// it passes the middle but never stopping, and keeping its shape. It comes back down above Start as the sheet
    /// rises.
    /// - Parameter accessibilityLabel: What VoiceOver says while the mark plays.
    case mark(accessibilityLabel: String)
    /// The Start sheet rises at once.
    case none
}
