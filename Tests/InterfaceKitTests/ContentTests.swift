import Foundation
import Testing
import UIKit
@testable import InterfaceKit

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

    @MainActor
    @Test func contactNameIsUnderlinedWhereverItIsWritten() {
        let name = "Kaizō Konpaku"
        let text = CreditsMarkup.attributedText(
            for: "I’m **kon** (Kaizō Konpaku). Write to *Kaizō Konpaku* any time.",
            naming: [name],
            compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)
        )
        let ranges = CreditsMarkup.ranges(of: name, in: text.string)
        #expect(ranges.count == 2)
        for range in ranges {
            #expect(text.attribute(.underlineStyle, at: range.location, effectiveRange: nil) != nil)
            #expect(text.attribute(.foregroundColor, at: range.upperBound - 1, effectiveRange: nil) as? UIColor == .label)
        }
        #expect(text.attribute(.underlineStyle, at: 0, effectiveRange: nil) == nil, "Only the name is underlined.")
        #expect(CreditsMarkup.ranges(of: "", in: text.string).isEmpty)
        #expect(CreditsMarkup.ranges(of: name, in: "No name here.").isEmpty)
    }

    @Test func founderCanBeReachedByName() {
        let founder = KaizoshaBrand.founder
        #expect(founder.name == "Kaizō Konpaku")
        #expect(founder.links.map(\.username) == ["kon@kaizosha.org", "kon.kaizosha.org"] + Array(repeating: "@kaizookonpaku", count: 5) + ["@KaizoKonpaku"])
        #expect(founder.links[0].url.absoluteString == "mailto:kon@kaizosha.org")
        let company = KaizoshaBrand.company
        #expect(company.links.map(\.username) == ["contact@kaizosha.org", "kaizosha.org", "@KaizoshaX", "@Kaizosha"])
        #expect(CreditsContent.madeByKaizosha(paragraphs: []).contacts == [founder, company])
        #expect((founder.links + company.links).allSatisfy { UIImage(systemName: $0.systemImage) != nil }, "Every link needs a real symbol.")
    }

    @Test func signatureAndFooterAreOptional() {
        let plain = CreditsContent(title: "Made by Kaizōsha.", paragraphs: ["One."])
        #expect(plain.signature == nil && plain.footer == nil && plain.contact == nil)
        let signed = CreditsContent(title: "Made by Kaizōsha.", paragraphs: ["One."], signature: "Kaizō", footer: "From me comes the future")
        #expect(signed.signature == "Kaizō" && signed.footer == "From me comes the future")
    }

    @MainActor
    @Test func signatureIsSetInTheScript() {
        #expect(UIFont(name: CreditsSignatureView.fontName, size: 20) != nil, "Snell Roundhand ships with iOS.")
        let font = CreditsSignatureView.font(compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
        #expect(font.fontName.hasPrefix("SnellRoundhand"))
    }

    @Test func konsHandIsOnePathOfInk() {
        let samples = KaizoshaHandwriting.samples
        #expect(samples.count > 100)
        #expect(samples.first?.startsStroke == true)
        #expect(zip(samples, samples.dropFirst()).allSatisfy { $1.length >= $0.length }, "Ink only accumulates.")
        #expect(samples.allSatisfy { $0.width > 0.5 && $0.width < 8 })
        let box = CGRect(origin: .zero, size: KaizoshaHandwriting.box)
        #expect(samples.allSatisfy { box.insetBy(dx: 2, dy: 2).contains($0.point) }, "The pen stays inside its box.")
        #expect(KaizoshaHandwriting.shaderPoints.count == samples.count * 4)
        #expect(KaizoshaHandwriting.shaderPoints[2] < 0, "The first point is where the pen comes down.")
    }

    @Test func konSignsAtAPensPace() {
        #expect(KaizoshaHandwriting.drawnLength(at: 0) == 0)
        let total = KaizoshaHandwriting.totalLength
        #expect(abs(KaizoshaHandwriting.drawnLength(at: 1) - total) < 0.001)
        let steps = (0...40).map { KaizoshaHandwriting.drawnLength(at: Double($0) / 40) }
        #expect(zip(steps, steps.dropFirst()).allSatisfy { $1 >= $0 })
        let start = CreditsSignatureView.handwriting(at: 0)
        #expect(start.drawn == 0 && start.drying == 0)
        let signed = CreditsSignatureView.handwriting(at: CreditsSignatureView.handwritingDuration + CreditsSignatureView.dryingDuration)
        #expect(abs(signed.drawn - total) < 0.001 && signed.drying == 1)
    }

    @Test func inkCrossesTheNameThenDries() {
        let start = CreditsSignatureView.ink(at: 0)
        #expect(start.progress == 0 && start.drying == 0)
        let midway = CreditsSignatureView.ink(at: CreditsSignatureView.writingDuration / 2)
        #expect(midway.progress > 0.2 && midway.progress < 0.8 && midway.drying == 0)
        let written = CreditsSignatureView.ink(at: CreditsSignatureView.writingDuration)
        #expect(abs(written.progress - 1) < 0.001 && written.drying > 0 && written.drying < 1)
        let dry = CreditsSignatureView.ink(at: CreditsSignatureView.writingDuration + CreditsSignatureView.dryingDuration)
        #expect(dry.drying == 1)
    }

    @MainActor
    @Test func footerIsSetInSpacedCapitals() {
        #expect(CreditsFooter.displayText("From me comes the future") == "FROM ME COMES THE FUTURE")
        let text = CreditsFooter.attributedText(for: "From me", compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
        #expect(text.string == "FROM ME")
        #expect(((text.attribute(.kern, at: 0, effectiveRange: nil) as? CGFloat) ?? 0) > 0)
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
        #expect(AppearancePreference.allCases.map(\.title) == ["Light", "System", "Dark"])
        #expect(InterfaceHaptics.Kind.allCases.map(\.title) == ["Opening Animation", "Logo", "Sheets", "Scrolling"])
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

@Suite("Review prompt")
struct ReviewPromptTests {
    private func freshDefaults() -> UserDefaults {
        UserDefaults(suiteName: "org.kaizosha.interfacekit.tests.\(UUID().uuidString)")!
    }

    @Test func waitsForEnoughUseOverSeveralDays() {
        let prompt = ReviewPrompt()
        let defaults = freshDefaults()
        #expect(!prompt.shouldRequest(uses: 4, activeDays: 3, version: "1.0", defaults: defaults))
        #expect(!prompt.shouldRequest(uses: 5, activeDays: 2, version: "1.0", defaults: defaults))
        #expect(prompt.shouldRequest(uses: 5, activeDays: 3, version: "1.0", defaults: defaults))
    }

    @Test func asksOnceForEachVersionAndNotTooOften() {
        let prompt = ReviewPrompt()
        let defaults = freshDefaults()
        let asked = Date(timeIntervalSinceReferenceDate: 1_000_000)
        prompt.markRequested(version: "1.0", defaults: defaults, now: asked)
        #expect(!prompt.shouldRequest(uses: 50, activeDays: 30, version: "1.0", defaults: defaults, now: asked.addingTimeInterval(200 * 86_400)))
        #expect(!prompt.shouldRequest(uses: 50, activeDays: 30, version: "1.1", defaults: defaults, now: asked.addingTimeInterval(119 * 86_400)))
        #expect(prompt.shouldRequest(uses: 50, activeDays: 30, version: "1.1", defaults: defaults, now: asked.addingTimeInterval(120 * 86_400)))
    }
}

@MainActor
@Suite("Text entry row")
struct TextEntryRowTests {
    @Test func restsAtThreeLinesAndStopsAtSix() {
        #expect(GlassTextEntryRow.height(fitting: 20, placeholder: 0, line: 20) == 60)
        #expect(GlassTextEntryRow.height(fitting: 90, placeholder: 0, line: 20) == 90)
        #expect(GlassTextEntryRow.height(fitting: 400, placeholder: 0, line: 20) == 120)
        #expect(GlassTextEntryRow.height(fitting: 20, placeholder: 80, line: 20) == 80)
    }

    @Test func textIsCutToTheLimit() {
        let row = GlassTextEntryRow(title: "Notes", placeholder: "", maximumLength: 5, identifier: "test.entry")
        row.text = "123456789"
        #expect(row.text == "12345")
    }
}

@MainActor
@Suite("Launch status bar")
struct LaunchStatusBarTests {
    @Test func statusBarIsHiddenOnlyWhileStartIsUncovered() {
        let launch = LaunchViewController(content: StartContent(
            headline: ["Example"],
            subtitle: "An example",
            primaryAction: .init(symbol: "square.grid.2x2", title: "Go"),
            secondaryAction: .init(symbol: "pencil.and.outline", title: "More"),
            byline: "Example by",
            agreement: "By using Example, you agree to:",
            terms: .init(title: "Terms of Service", url: KaizoshaBrand.terms),
            privacy: .init(title: "Privacy Policy", url: KaizoshaBrand.privacy)
        ))
        #expect(launch.prefersStatusBarHidden)
        launch.setStartCovered(true)
        #expect(!launch.prefersStatusBarHidden)
        launch.setStartCovered(false)
        #expect(launch.prefersStatusBarHidden)
    }

    @Test func statusBarCanStayHiddenThroughout() {
        let launch = LaunchViewController(content: StartContent(
            headline: ["Example"],
            subtitle: "An example",
            primaryAction: .init(symbol: "square.grid.2x2", title: "Go"),
            secondaryAction: .init(symbol: "pencil.and.outline", title: "More"),
            byline: "Example by",
            agreement: "By using Example, you agree to:",
            terms: .init(title: "Terms of Service", url: KaizoshaBrand.terms),
            privacy: .init(title: "Privacy Policy", url: KaizoshaBrand.privacy)
        ))
        launch.keepsStatusBarHidden = true
        launch.setStartCovered(true)
        #expect(launch.prefersStatusBarHidden)
        launch.setStartCovered(false)
        #expect(launch.prefersStatusBarHidden)
    }
}

@MainActor
@Suite("Stacked sheets")
struct StackedSheetTests {
    private let halves = SheetWindow(
        kind: .beside, leadingRoom: CGSize(width: 688, height: 1032), trailingRoom: CGSize(width: 688, height: 1032)
    )

    private func sheets() throws -> (start: UIViewController, below: UISheetPresentationController,
                                     preferences: UIViewController, above: UISheetPresentationController) {
        let start = UIViewController(), preferences = UIViewController()
        start.modalPresentationStyle = .pageSheet
        preferences.modalPresentationStyle = .pageSheet
        return (start, try #require(start.sheetPresentationController),
                preferences, try #require(preferences.sheetPresentationController))
    }

    /// By default a sheet opens normally: where Start rises in a compact
    /// window and as a centered page in a regular one, upright or on its side.
    /// Only beside a fold does it stand at the right with Start.
    @Test func standardPlacementFollowsTheWindow() {
        func window(_ kind: SheetWindow.Kind) -> SheetWindow { SheetWindow(kind: kind, leadingRoom: .zero, trailingRoom: .zero) }
        let standard = SheetPlacement.standard
        #expect(standard.style(in: window(.compact)) == .withStart)
        #expect(standard.style(in: window(.regular)) == .page)
        #expect(standard.style(in: window(.beside)) == .page)
        #expect(standard.style(in: window(.folded)) == .trailing)
        #expect(SheetPlacement() == .standard)

        var custom = SheetPlacement.always(.form)
        #expect(custom.style(in: window(.folded)) == .form)
        custom.beside = .leading
        #expect(custom == SheetPlacement(compact: .form, regular: .form, beside: .leading, folded: .form))
    }

    /// With Start, a sheet takes Start's place at the same edge and size, and
    /// Start stays its size beneath it.
    @available(iOS 27.0, *)
    @Test func withStartStandsWhereTheSheetBelowStands() throws {
        let (start, below, preferences, above) = try sheets()
        below.preferredPlacement = .trailing
        below.prefersPageSizing = false
        below.prefersEdgeAttachedInCompactHeight = true
        below.widthFollowsPreferredContentSizeWhenEdgeAttached = true
        start.preferredContentSize = CGSize(width: 339, height: 466)

        above.stand(over: below, as: .withStart, in: halves)
        #expect(above.preferredPlacement == .trailing)
        #expect(!above.prefersPageSizing)
        #expect(above.prefersEdgeAttachedInCompactHeight)
        #expect(above.widthFollowsPreferredContentSizeWhenEdgeAttached)
        #expect(preferences.preferredContentSize == start.preferredContentSize)
        #expect(above.detents.map(\.identifier) == [.large])
        #expect(above.largestUndimmedDetentIdentifier == .large)

        below.preferredPlacement = .automatic
        below.prefersPageSizing = true
        below.prefersEdgeAttachedInCompactHeight = false
        below.widthFollowsPreferredContentSizeWhenEdgeAttached = false
        above.stand(over: below, as: .withStart, in: halves)
        #expect(above.preferredPlacement == .automatic)
        #expect(above.prefersPageSizing)
        #expect(preferences.preferredContentSize == .zero)
        #expect(above.largestUndimmedDetentIdentifier == .large)
    }

    /// At an edge, a sheet stands the full height of the window, as wide as
    /// the room on that side of the fold, and leaves the mark undimmed.
    @available(iOS 27.0, *)
    @Test func edgeSheetsTakeTheRoomOnTheirSide() throws {
        let (_, below, preferences, above) = try sheets()
        let folded = SheetWindow(
            kind: .beside, leadingRoom: CGSize(width: 470, height: 900), trailingRoom: CGSize(width: 490, height: 900)
        )
        above.stand(over: below, as: .trailing, in: folded)
        #expect(above.preferredPlacement == .trailing)
        #expect(!above.prefersPageSizing)
        #expect(above.prefersEdgeAttachedInCompactHeight)
        #expect(above.widthFollowsPreferredContentSizeWhenEdgeAttached)
        #expect(preferences.preferredContentSize == folded.trailingRoom)
        #expect(above.largestUndimmedDetentIdentifier == .large)

        above.stand(over: below, as: .leading, in: folded)
        #expect(above.preferredPlacement == .leading)
        #expect(preferences.preferredContentSize == folded.leadingRoom)
    }

    /// A page or a form is centered, even while Start stands beside the mark. Like every
    /// kit sheet it dims nothing, which would turn its glass gray. On an iPhone on its
    /// side it fills the screen, as a normal sheet does.
    @available(iOS 27.0, *)
    @Test func pagesAndFormsAreCenteredAndClear() throws {
        let (start, below, preferences, above) = try sheets()
        below.preferredPlacement = .trailing
        below.prefersPageSizing = false
        below.widthFollowsPreferredContentSizeWhenEdgeAttached = true
        start.preferredContentSize = CGSize(width: 688, height: 1032)

        above.stand(over: below, as: .page, in: halves)
        #expect(above.preferredPlacement == .automatic)
        #expect(above.prefersPageSizing)
        #expect(!above.prefersEdgeAttachedInCompactHeight)
        #expect(!above.widthFollowsPreferredContentSizeWhenEdgeAttached)
        #expect(preferences.preferredContentSize == .zero)
        #expect(above.largestUndimmedDetentIdentifier == .large)

        above.stand(over: below, as: .form, in: halves)
        #expect(above.preferredPlacement == .automatic)
        #expect(!above.prefersPageSizing)
        #expect(above.largestUndimmedDetentIdentifier == .large)
    }
}

@MainActor
@Suite("Start's buttons")
struct SegmentActionControlTests {
    /// A toolbar places its items a moment after layout. The controls have to
    /// end up in their own frames, or two side by side stand at different heights.
    @Test func controlsFillTheirFramesOnceTheToolbarSettles() async throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.isHidden = false
        let controls = [CGSize(width: 280, height: 54), CGSize(width: 54, height: 54)].map { size in
            let control = SegmentActionControl(identifier: "test") {}
            control.setContent(symbol: "pencil.and.outline", title: nil)
            control.frame = CGRect(origin: CGPoint(x: 24, y: 850), size: size)
            window.addSubview(control)
            return control
        }
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(200))
        for control in controls { control.frame.origin.y = 600 }
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(600))
        for control in controls {
            #expect(abs(control.segmentFrame.midX - control.bounds.midX) <= 0.5)
            #expect(abs(control.segmentFrame.midY - control.bounds.midY) <= 0.5)
        }
    }
}
