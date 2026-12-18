import Testing
import UIKit
@testable import InterfaceKit

@Suite("Even segments")
struct EvenSegmentTests {
    @Test func spareRoomIsSharedEqually() {
        #expect(EvenSegmentedControl.widths(of: [10, 40, 70], in: 180) == [30, 60, 90])
    }

    @Test func tooLittleRoomShrinksThemTogether() {
        #expect(EvenSegmentedControl.widths(of: [50, 150], in: 100) == [25, 75])
    }

    @MainActor @Test func aLongChoiceIsWiderThanAShortOne() {
        let control = EvenSegmentedControl(items: ["S", "Extra Large"])
        control.frame = CGRect(x: 0, y: 0, width: control.fittingWidth, height: 32)
        control.layoutIfNeeded()
        #expect(control.widthForSegment(at: 1) > control.widthForSegment(at: 0))
        #expect(control.fittingWidth > EvenSegmentedControl.segmentInset * 4)
    }
}

@MainActor @Suite("Search dictation")
struct SearchDictationTests {
    /// A bar keeps its height at the accessibility sizes, so the microphone in its field stops growing there.
    @Test func theMicrophoneFitsItsFieldAtEveryTextSize() throws {
        SearchDictation.listen = { AsyncThrowingStream { $0.finish() } }
        defer { SearchDictation.listen = nil }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        let field = UITextField(frame: CGRect(x: 0, y: 0, width: 300, height: 48))
        window.addSubview(field)
        window.isHidden = false
        SearchDictationButton.attach(to: field)
        func height(at size: UIContentSizeCategory) throws -> CGFloat {
            window.traitOverrides.preferredContentSizeCategory = size
            window.layoutIfNeeded()
            return try #require((field.rightView as? SearchDictationButton)?.imageView).bounds.height
        }
        let ordinary = try height(at: .large), largest = try height(at: .extraExtraExtraLarge)
        #expect(ordinary > 0 && ordinary < largest)
        #expect(largest <= 44)
        #expect(try height(at: .accessibilityExtraExtraExtraLarge) == largest)
    }

    /// One test, since `listen` is shared by every field.
    @Test func theButtonComesWithAListenerAndOnlyOnce() {
        SearchDictation.listen = nil
        let plain = UITextField()
        SearchDictationButton.attach(to: plain)
        #expect(plain.rightView == nil, "With no listener there should be no button.")

        SearchDictation.listen = { AsyncThrowingStream { $0.finish() } }
        defer { SearchDictation.listen = nil }
        let field = UITextField()
        SearchDictationButton.attach(to: field)
        let first = field.rightView
        #expect(first is SearchDictationButton)
        SearchDictationButton.attach(to: field)
        #expect(field.rightView === first)
    }
}
