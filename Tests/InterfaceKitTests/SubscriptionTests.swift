import SwiftUI
import Testing
import UIKit
@testable import InterfaceKit

@Suite("Subscription sheet")
@MainActor
struct SubscriptionTests {
    /// The emblem never turns back or leaps while the plans go one way.
    @Test func theEmblemFollowsThePlansSteadily() {
        let steps = stride(from: CGFloat(500), through: 60, by: -4).map {
            SubscriptionEmblemStage.progress(of: $0, from: 440, to: 84)
        }
        #expect(steps.first == 0 && steps.last == 1)
        for (before, after) in zip(steps, steps.dropFirst()) {
            #expect(after >= before)
            #expect(after - before < 0.02)
        }
    }

    @Test func aSheetWithNoRoomToTravelStillArrives() {
        #expect(SubscriptionEmblemStage.progress(of: 100, from: 100, to: 100) == 0)
        #expect(SubscriptionEmblemStage.progress(of: 90, from: 100, to: 100) == 1)
    }

    /// Every word of the sheet is translated, and a plan's name stands before its price in all of them.
    @Test func everyLanguageHasTheSheetsWords() throws {
        let words = ["Subscribe", "Buy Once", "Cancel anytime", "Restore Purchases", "Plans Unavailable", "Loading Plans"]
        let languages = Bundle.module.localizations.filter { $0 != "en" && $0 != "Base" }
        #expect(languages.count >= 22)
        for language in languages {
            let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
            let bundle = try #require(Bundle(path: path))
            for word in words {
                #expect(bundle.localizedString(forKey: word, value: "missing", table: nil) != "missing", "\(word) in \(language)")
            }
            let sentence = String(format: bundle.localizedString(forKey: "Subscribe to %@, %@", value: nil, table: nil), "NAME", "PRICE")
            let name = try #require(sentence.range(of: "NAME")), price = try #require(sentence.range(of: "PRICE"))
            #expect(name.lowerBound < price.lowerBound, "\(language)")
        }
    }
}
