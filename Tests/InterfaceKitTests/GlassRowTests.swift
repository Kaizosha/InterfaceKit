import Testing
import UIKit
@testable import InterfaceKit

@MainActor @Suite("Glass rows")
struct GlassRowTests {
    /// The words a row shows, in every label inside it.
    private func words(in view: UIView) -> [UILabel] {
        view.subviews.flatMap { subview -> [UILabel] in
            if let label = subview as? UILabel { return (label.text ?? "").isEmpty ? [] : [label] }
            return words(in: subview)
        }
    }

    private func rows() -> [UIView] {
        [
            GlassRowButton(title: "Show New Speech in the Dynamic Island", value: "On for every conversation",
                           destination: .pushedPage, identifier: "row"),
            GlassSwitchRow(title: "Show New Speech in the Dynamic Island", identifier: "switch") { _ in },
            GlassValueRow(title: "Conversations kept on this iPhone", value: "1,204 conversations", identifier: "value"),
            GlassSelectionRow(title: "Speak with the people around you on their own iPhones", identifier: "choice") {},
        ]
    }

    /// Like a row in Settings, a long title or value ends in an ellipsis rather than taking a second line.
    @Test func aRowKeepsItsWordsToOneLine() {
        for row in rows() {
            let labels = words(in: row)
            #expect(!labels.isEmpty)
            #expect(labels.allSatisfy { $0.numberOfLines == 1 && $0.lineBreakMode == .byTruncatingTail })
        }
    }

    /// At the accessibility text sizes the words wrap, so none are cut short.
    @Test func accessibilitySizesWrap() {
        for row in rows() {
            row.traitOverrides.preferredContentSizeCategory = .accessibilityExtraLarge
            row.updateTraitsIfNeeded()
            #expect(words(in: row).allSatisfy { $0.numberOfLines == 0 })
            row.traitOverrides.preferredContentSizeCategory = .large
            row.updateTraitsIfNeeded()
            #expect(words(in: row).allSatisfy { $0.numberOfLines == 1 })
        }
    }
}
