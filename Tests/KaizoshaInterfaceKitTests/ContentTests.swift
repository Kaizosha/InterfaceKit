import Foundation
import Testing
import UIKit
@testable import KaizoshaInterfaceKit

@Suite("Credits markup")
struct CreditsMarkupTests {
    @Test func boldAndItalicBecomeRuns() {
        let runs = CreditsMarkup.runs(in: "**Kaizōsha** builds *useful* software.")
        #expect(runs == [
            .init(text: "Kaizōsha", isBold: true),
            .init(text: " builds "),
            .init(text: "useful", isItalic: true),
            .init(text: " software."),
        ])
    }

    @Test func plainTextDropsEveryMarker() {
        #expect(CreditsMarkup.plainText("**A** and *b* and ***c***") == "A and b and c")
        #expect(CreditsMarkup.plainText("no markers") == "no markers")
        #expect(CreditsMarkup.plainText("") == "")
    }

    @MainActor
    @Test func paragraphsAreJustifiedAndMonospaced() {
        let text = CreditsMarkup.attributedText(for: "**Bold** plain", compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
        #expect(text.string == "Bold plain")
        let style = text.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        #expect(style?.alignment == .justified)
        let font = text.attribute(.font, at: 0, effectiveRange: nil) as? UIFont
        #expect(font?.fontDescriptor.symbolicTraits.contains(.traitBold) == true)
        #expect(font?.fontDescriptor.symbolicTraits.contains(.traitMonoSpace) == true)
    }
}

@MainActor
@Suite("Saved choices", .serialized)
struct PreferencesTests {
    private func withFreshDefaults(_ body: () -> Void) {
        let name = "org.kaizosha.interfacekit.tests.\(UUID().uuidString)"
        let previous = InterfacePreferences.defaults
        InterfacePreferences.defaults = UserDefaults(suiteName: name)!
        defer {
            InterfacePreferences.defaults.removePersistentDomain(forName: name)
            InterfacePreferences.defaults = previous
        }
        body()
    }

    @Test func hapticsStartOnAndRememberBeingTurnedOff() {
        withFreshDefaults {
            for kind in InterfaceHaptics.Kind.allCases { #expect(InterfaceHaptics.isEnabled(kind)) }
            InterfaceHaptics.setEnabled(false, for: .logo)
            #expect(!InterfaceHaptics.isEnabled(.logo))
            #expect(InterfaceHaptics.isEnabled(.sheets))
            InterfaceHaptics.reset()
            #expect(InterfaceHaptics.isEnabled(.logo))
        }
    }

    @Test func appearanceDefaultsToSystemAndIgnoresUnknownValues() {
        withFreshDefaults {
            #expect(InterfaceAppearance.current == .system)
            InterfacePreferences.defaults.set("dark", forKey: AppearancePreference.key)
            #expect(InterfaceAppearance.current == .dark)
            InterfacePreferences.defaults.set("sepia", forKey: AppearancePreference.key)
            #expect(InterfaceAppearance.current == .system)
        }
    }

    @Test func settingsAppResetNeedsBothSwitches() {
        withFreshDefaults {
            let defaults = InterfacePreferences.defaults
            InterfaceHaptics.setEnabled(false, for: .sheets)
            defaults.set("dark", forKey: InterfacePreferences.SettingsKey.appearance)

            defaults.set(true, forKey: InterfacePreferences.SettingsKey.resetRequested)
            #expect(!InterfacePreferences.synchronizeWithSystemSettings())
            #expect(InterfaceAppearance.current == .dark)
            #expect(defaults.string(forKey: InterfacePreferences.SettingsKey.installedVersion) == InstalledVersion.description)

            defaults.set(true, forKey: InterfacePreferences.SettingsKey.resetConfirmed)
            #expect(InterfacePreferences.synchronizeWithSystemSettings())
            #expect(InterfaceAppearance.current == .system)
            #expect(InterfaceHaptics.isEnabled(.sheets))
            #expect(!defaults.bool(forKey: InterfacePreferences.SettingsKey.resetRequested))
            #expect(!defaults.bool(forKey: InterfacePreferences.SettingsKey.resetConfirmed))
        }
    }

    @MainActor
    @Test func systemSectionHoldsOnlyWhatTheDeviceSupports() {
        let section = PreferencesSection.system()
        let identifiers = section.rows.compactMap { row -> String? in
            if case .link(_, _, _, let identifier, _) = row { return identifier }
            return nil
        }
        #expect(section.title == "System")
        #expect(identifiers.last == "preferences.systemSettings")
        #expect(identifiers.contains("preferences.haptics") == InterfaceHaptics.isSupported)
    }

    @Test func kitStringsResolveFromThePackageBundle() {
        #expect(AppearancePreference.allCases.map(\.title) == ["System", "Light", "Dark"])
        #expect(InterfaceHaptics.Kind.allCases.map(\.title) == ["Opening Animation", "Logo", "Sheets"])
    }
}

@MainActor
@Suite("Screens")
struct ScreenTests {
    private let help = HelpContent(
        title: "How to Use",
        searchPrompt: "Search Help",
        sections: [
            .init(title: "One", topics: [.init(id: "a", question: "Alpha?", answer: "First answer.")]),
            .init(title: "Two", topics: [.init(id: "b", question: "Beta?", answer: "Second answer.")]),
        ],
        expandedTopicIDs: ["a"]
    )

    @Test func helpShowsASectionForEachGroupOfTopics() {
        let controller = HelpViewController(content: help)
        controller.loadViewIfNeeded()
        #expect(controller.title == "How to Use")
        #expect(controller.contentStack.arrangedSubviews.count == 2)
        #expect(controller.matches("anything at all"))
    }

    @Test func versionShowsTheNewestReleaseFirst() {
        let controller = VersionViewController(content: VersionContent(
            subtitle: "What’s New",
            menuTitle: "App Version",
            searchPrompt: "Search",
            releases: [
                .init(version: "2.0", sections: [.init(title: "New", features: [.init(id: "x", title: "X", detail: "Detail")])]),
                .init(version: "1.0", sections: []),
            ]
        ))
        controller.loadViewIfNeeded()
        #expect(controller.title == "v2.0")
        // One section, then the installed build line.
        #expect(controller.contentStack.arrangedSubviews.count == 2)
    }

    @Test func versionWithNoReleasesShowsNothing() {
        let controller = VersionViewController(content: VersionContent(
            subtitle: "", menuTitle: "", searchPrompt: "", releases: []
        ))
        controller.loadViewIfNeeded()
        #expect(controller.title == nil)
        #expect(controller.contentStack.arrangedSubviews.isEmpty)
    }

    @Test func rowsReadTheirTitleAndValueTogether() {
        let row = GlassRowButton(title: "App Version", value: "2.0 (6)", destination: .sheet, identifier: "row")
        #expect(row.accessibilityLabel == "App Version, 2.0 (6)")
        row.rowValue = nil
        #expect(row.accessibilityLabel == "App Version")
    }

    @Test func everyDestinationHasASymbol() {
        let all: [RowDestination] = [.pushedPage, .sheet, .webPage, .appStore, .externalApplication, .menu, .disclosure]
        for destination in all {
            #expect(UIImage(systemName: destination.systemImage) != nil)
        }
    }

    @Test func brandLinksPointAtKaizosha() {
        for url in [KaizoshaBrand.website, KaizoshaBrand.terms, KaizoshaBrand.privacy, KaizoshaBrand.contact] {
            #expect(url.host() == "kaizosha.org")
        }
    }
}
