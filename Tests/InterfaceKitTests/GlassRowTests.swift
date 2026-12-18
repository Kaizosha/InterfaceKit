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
            #expect(words(in: row).allSatisfy { $0.numberOfLines > 1 })
            row.traitOverrides.preferredContentSizeCategory = .large
            row.updateTraitsIfNeeded()
            #expect(words(in: row).allSatisfy { $0.numberOfLines == 1 })
        }
    }

    /// A word too long for the row has one line and shrinks to it, so it is never broken in two.
    @Test func aLongWordIsNotBrokenAtTheAccessibilitySizes() {
        let row = GlassRowButton(title: "Notifications", destination: .pushedPage, identifier: "row")
        row.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        row.updateTraitsIfNeeded()
        #expect(words(in: row).allSatisfy { $0.numberOfLines == 1 && $0.adjustsFontSizeToFitWidth })
    }

    /// At the accessibility text sizes a value stands beneath its title, and the row's corners stay clear of both.
    @Test func aValueStandsBeneathItsTitleAtTheAccessibilitySizes() throws {
        let row = GlassRowButton(title: "Source", value: "English (United States)", destination: .sheet, identifier: "row")
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        row.translatesAutoresizingMaskIntoConstraints = false
        window.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: window.topAnchor),
            row.leadingAnchor.constraint(equalTo: window.leadingAnchor),
            row.widthAnchor.constraint(equalToConstant: 370),
        ])
        window.isHidden = false
        func lay(_ size: UIContentSizeCategory) throws -> (title: CGRect, value: CGRect) {
            window.traitOverrides.preferredContentSizeCategory = size
            window.layoutIfNeeded()
            let labels = words(in: row)
            let title = try #require(labels.first), value = try #require(labels.last)
            return (title.convert(title.bounds, to: row), value.convert(value.bounds, to: row))
        }
        let beside = try lay(.large)
        #expect(beside.value.minX > beside.title.maxX)
        #expect(row.configuration?.cornerStyle == .capsule)
        let beneath = try lay(.accessibilityExtraExtraExtraLarge)
        #expect(beneath.value.minY >= beneath.title.maxY)
        #expect(row.configuration?.cornerStyle == .fixed)
    }

    /// A value beneath its title does not narrow the page to the width of its words.
    @Test(arguments: [UIContentSizeCategory.large, .accessibilityMedium, .accessibilityExtraExtraExtraLarge])
    func rowsFillThePage(at size: UIContentSizeCategory) {
        let page = PreferencesViewController(content: PreferencesContent(title: "Preferences", sections: [
            .init(title: "Languages", rows: [
                .link(title: "Source", value: "English (United States)", destination: .sheet, identifier: "source") { _ in },
                .link(title: "Notifications", destination: .pushedPage, identifier: "notifications") { _ in },
            ]),
        ]))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.traitOverrides.preferredContentSizeCategory = size
        window.rootViewController = page
        window.isHidden = false
        window.layoutIfNeeded()
        func buttons(in view: UIView) -> [GlassRowButton] {
            view.subviews.flatMap { ($0 as? GlassRowButton).map { [$0] } ?? buttons(in: $0) }
        }
        let rows = buttons(in: page.view)
        #expect(rows.count >= 2)
        #expect(rows.allSatisfy { abs($0.bounds.width - (402 - 2 * InterfaceLayout.groupedContentInset)) < 1 })
    }
}
