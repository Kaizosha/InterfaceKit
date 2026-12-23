import InterfaceKit
import SwiftUI

/// The subscription sheet with made-up plans. Nothing here talks to the App Store, and nothing is bought.
struct SubscriptionExample: View {
    @State private var isSubscribed = false

    var body: some View {
        SubscriptionSheet(content: Self.content, store: store, isSubscribed: isSubscribed) { progress in
            // The mark steps up a little as it comes to stand beside the headline.
            KaizoshaMarkArtwork(height: 132, pillars: .glass)
                .scaleEffect(1 + 0.12 * progress)
        } scene: {
            SubscriptionScene(feature: $0.id)
        }
        .tint(.primary)
    }

    private var store: SubscriptionStore {
        SubscriptionStore(
            plans: {
                [
                    SubscriptionPlan(id: "annual", title: "Annual", name: "Example Annual", price: "$14.99"),
                    SubscriptionPlan(id: "monthly", title: "Monthly", name: "Example Monthly", price: "$1.99"),
                    SubscriptionPlan(id: "lifetime", title: "Lifetime", name: "Example Lifetime", price: "$39.99", isOneTime: true),
                ]
            },
            purchase: { _ in
                try await Task.sleep(for: .seconds(0.6))
                return true
            },
            restore: {
                try await Task.sleep(for: .seconds(0.6))
                isSubscribed = true
            }
        )
    }

    private static let content = SubscriptionContent(
        headline: ["Where", "Words", "Meet."],
        tagline: "an example. nothing here is bought.",
        features: [
            SubscriptionFeature(id: "nearby", title: "Nearby",
                                explanation: "Every feature has a sentence or two, shown when it is tapped."),
            SubscriptionFeature(id: "pronunciation", title: "Pronunciation",
                                explanation: "Pull the sheet up: each feature plays a scene of its own in the middle."),
            SubscriptionFeature(id: "transcript", title: "Transcript",
                                explanation: "The strip moves by itself, and can be dragged either way."),
            SubscriptionFeature(id: "privacy", title: "Privacy",
                                explanation: "The kit never sees a payment. The app talks to the App Store."),
        ],
        terms: URL(string: "https://kaizosha.org/terms")!,
        privacy: URL(string: "https://kaizosha.org/privacy")!,
        credits: KaizoshaExample.credits
    )
}
