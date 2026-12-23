import CoreGraphics
import Foundation

/// What a `SubscriptionSheet` says. The app supplies the words; the kit owns the layout, glass, motion and haptics.
public struct SubscriptionContent {
    /// The promise beside the emblem, a line each. On an iPhone on its side they stand on one line.
    public var headline: [String]
    /// One sentence beneath the headline.
    public var tagline: String
    /// What the subscription gives, in the strip that moves by itself.
    public var features: [SubscriptionFeature]
    public var terms: URL
    public var privacy: URL
    /// Shown as thanks once something was bought. Without it the sheet closes.
    public var credits: CreditsContent?

    public init(
        headline: [String], tagline: String, features: [SubscriptionFeature], terms: URL, privacy: URL,
        credits: CreditsContent? = nil
    ) {
        self.headline = headline
        self.tagline = tagline
        self.features = features
        self.terms = terms
        self.privacy = privacy
        self.credits = credits
    }
}

/// One thing a subscription gives.
public struct SubscriptionFeature: Identifiable, Hashable, Sendable {
    public let id: String
    /// A word or two, for the strip.
    public let title: String
    /// A sentence or two, shown when the feature is tapped.
    public let explanation: String

    public init(id: String, title: String, explanation: String) {
        self.id = id
        self.title = title
        self.explanation = explanation
    }
}

/// One way to pay.
public struct SubscriptionPlan: Identifiable, Hashable, Sendable {
    /// The product's identifier in the App Store.
    public let id: String
    /// One word where there are three plans, such as "Annual".
    public let title: String
    /// The product's whole name, for VoiceOver.
    public let name: String
    /// The price as the App Store writes it.
    public let price: String
    /// Whether it is bought once instead of renewed.
    public let isOneTime: Bool

    public init(id: String, title: String, name: String, price: String, isOneTime: Bool = false) {
        self.id = id
        self.title = title
        self.name = name
        self.price = price
        self.isOneTime = isOneTime
    }
}

/// What a `SubscriptionSheet` asks the app to do with the App Store. The kit never talks to StoreKit about products.
public struct SubscriptionStore {
    /// The plans in the order they are shown, the first one chosen.
    public var plans: @MainActor () async throws -> [SubscriptionPlan]
    /// Buys a plan. `false` when the person changed their mind; throw what went wrong, and the sheet says it.
    public var purchase: @MainActor (SubscriptionPlan) async throws -> Bool
    /// Restores purchases. The sheet closes when `isSubscribed` then becomes true.
    public var restore: @MainActor () async throws -> Void

    public init(
        plans: @escaping @MainActor () async throws -> [SubscriptionPlan],
        purchase: @escaping @MainActor (SubscriptionPlan) async throws -> Bool,
        restore: @escaping @MainActor () async throws -> Void
    ) {
        self.plans = plans
        self.purchase = purchase
        self.restore = restore
    }
}

/// The sizes an app draws its emblem and scenes at, and the numbers the sheet is laid out with.
public enum SubscriptionLayout {
    /// The square the emblem is drawn in. The sheet makes it smaller where there is less room.
    public static let emblemSize = CGSize(width: 164, height: 164)
    /// The square a feature's scene is drawn in, which the sheet scales as a whole to the room there is.
    public static let sceneSize = CGSize(width: 320, height: 320)

    static let largestSceneScale: CGFloat = 1.3
    /// The least room under the features for a scene to show, and how long one takes to give way to the next.
    static let leastSceneRoom: CGFloat = 210
    static let sceneChange = 0.6

    /// How much of the page shows above the plans at their half height.
    static let shareAbovePlans: CGFloat = 0.454
    /// The most of that space the emblem takes, and its side beside the headline.
    static let emblemShareOfSpace: CGFloat = 0.5
    static let emblemBesideHeadline: CGFloat = 108
    /// How far below the top of the space the plans' top edge is when the emblem has arrived.
    static let emblemArrival: CGFloat = 24
    /// How much further than in the frame before the plans can move in one frame. More is a reading to wait out.
    static let emblemLeap: CGFloat = 40

    /// The feature strip at full height: how soon it starts, how long each scene plays, and the glide between two.
    static let tourStart = Duration.seconds(0.5)
    static let tourPlaying = Duration.seconds(6.4)
    static let tourGlide = 0.7
    static let stripPointsPerSecond: CGFloat = 18

    static let spacing: CGFloat = 8
    static let wideSpacing: CGFloat = 12
    static let controlSpacing: CGFloat = 10
    static let bottomInset: CGFloat = 20
    static let actionHeight: CGFloat = 66
    static let actionLabelHeight: CGFloat = 34
    static let planMenuHeight: CGFloat = 60
    static let closeSymbol: CGFloat = 22
    static let tapTarget: CGFloat = 44
}
