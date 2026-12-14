import Foundation
import Testing
import UIKit
@testable import KaizoshaInterfaceKit

@MainActor
@Suite("Preferences search")
struct PreferencesSearchTests {
    @Test func aRowIsFoundByItsTitleValueAndKeywords() {
        let row = PreferencesRow.link(title: "Source", value: "Japanese", destination: .sheet, identifier: "x") { _ in }
            .keywords("speech input")
        #expect(row.searchText.contains("Source"))
        #expect(row.searchText.contains("Japanese"))
        #expect(row.searchText.contains("speech input"))
    }

    @Test func keywordsNeverChangeTheRowItself() {
        let row = PreferencesRow.note("Beneath").keywords("hidden").keywords("more")
        guard case .note(let text) = row.unwrapped else {
            Issue.record("The row beneath the keywords is the note.")
            return
        }
        #expect(text == "Beneath")
        #expect(row.searchText == "Beneath hidden more")
    }

    @Test func valuesAreReadWhenSearched() {
        var count = 1
        let row = PreferencesRow.value(title: "Locked", identifier: "x") { "\(count)" }
        #expect(row.searchText == "Locked 1")
        count = 2
        #expect(row.searchText == "Locked 2")
    }

    @Test func searchIsThereOnlyWithAPrompt() {
        let plain = PreferencesViewController(content: PreferencesContent(title: "Preferences", sections: []))
        let searchable = PreferencesViewController(
            content: PreferencesContent(title: "Preferences", sections: [], searchPrompt: "Search Preferences")
        )
        #expect(!plain.showsSearch)
        #expect(searchable.showsSearch)
        #expect(searchable.searchPrompt == "Search Preferences")
    }
}

@MainActor
@Suite("App haptic kinds", .serialized)
struct AppHapticKindTests {
    @Test func anAppKindIsOnUntilTurnedOffAndResetsWithTheRest() throws {
        let suite = "haptics-\(UUID().uuidString)"
        let saved = InterfacePreferences.defaults
        let savedKinds = InterfaceHaptics.appKinds
        InterfacePreferences.defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            InterfacePreferences.defaults.removePersistentDomain(forName: suite)
            InterfacePreferences.defaults = saved
            InterfaceHaptics.appKinds = savedKinds
        }
        let controls = InterfaceHaptics.AppKind(id: "controls", title: "Taps & Selections")
        InterfaceHaptics.appKinds = [controls]
        #expect(controls.key == "org.kaizosha.interfacekit.haptics.app.controls.v1")
        #expect(InterfaceHaptics.isEnabled(controls))
        #expect(InterfaceHaptics.isAtDefaults)

        InterfaceHaptics.setEnabled(false, for: controls)
        #expect(!InterfaceHaptics.isEnabled(controls))
        #expect(!InterfaceHaptics.isAtDefaults)

        InterfaceHaptics.reset()
        #expect(InterfaceHaptics.isEnabled(controls))
        #expect(InterfaceHaptics.isAtDefaults)
    }
}

@Suite("SwiftUI sheets")
struct InterfaceSheetConfigurationTests {
    @Test func detentsAreOrderedShortestFirst() {
        #expect(InterfaceSheetConfiguration(detents: [.large, .medium]).ordered == [.medium, .large])
        #expect(InterfaceSheetConfiguration().ordered == [.large])
    }
}
