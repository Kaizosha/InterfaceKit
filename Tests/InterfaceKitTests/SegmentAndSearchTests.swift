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

@MainActor @Suite("Steady segments")
struct SteadySegmentTests {
    /// Set again while a sheet moves, as SwiftUI does, the system's words shrink to nothing and grow back.
    @Test func wordsStayOutOfAnAnimationAroundTheControl() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        let page = UIViewController()
        window.rootViewController = page
        window.isHidden = false
        func labels(in view: UIView) -> [UILabel] {
            (view as? UILabel).map { [$0] } ?? view.subviews.flatMap { labels(in: $0) }
        }
        func movingLabels(in control: UISegmentedControl) -> Int {
            control.frame = CGRect(x: 20, y: 100, width: 300, height: 49)
            control.selectedSegmentIndex = 0
            page.view.addSubview(control)
            page.view.layoutIfNeeded()
            UIView.animate(withDuration: 1) {
                control.frame.size.width = 340
                control.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 15)], for: .normal)
                page.view.layoutIfNeeded()
            }
            #expect(labels(in: control).count == 3)
            return labels(in: control).filter { !($0.layer.animationKeys() ?? []).isEmpty }.count
        }
        #expect(movingLabels(in: UISegmentedControl(items: ["Annual", "Monthly", "Lifetime"])) == 3)
        #expect(movingLabels(in: SteadySegmentedControl(items: ["Annual", "Monthly", "Lifetime"])) == 0)
    }
}

@MainActor @Suite("The screen behind a sheet")
struct SheetShieldTests {
    @Test func aScreenMovesBackLikeASheet() {
        let size = CGSize(width: 402, height: 874)
        let still = SheetShield.place(of: size, movedBack: 0, below: 62, sheetScale: 1)
        #expect(still.scale == 1 && still.offset == 0)
        // As the system leaves a sheet: 16 points at each side, and its top edge 10 above the sheet's.
        let back = SheetShield.place(of: size, movedBack: 1, below: 62, sheetScale: 1)
        #expect(abs(size.width * back.scale - 370) < 0.01)
        #expect(abs(size.height * (1 - back.scale) / 2 + back.offset - 52) < 0.01)
        // Beneath a sheet that has moved back itself, it is narrower than that sheet.
        let further = SheetShield.place(of: size, movedBack: 1, below: 62, sheetScale: back.scale)
        #expect(size.width * further.scale < size.width * back.scale - 20)
    }

    @Test func itStaysWhereASheetLeavesTheSidesOpen() {
        #expect(SheetShield.reachesSides(sheetWidth: 402, of: 402))
        #expect(!SheetShield.reachesSides(sheetWidth: 0, of: 402))
        // A folded iPhone Duo: black would show down both sides of the sheet.
        #expect(!SheetShield.reachesSides(sheetWidth: 446, of: 466))
    }

    @Test func theStatusBarTurnsLightOnlyAboveThePage() {
        #expect(SheetShield.prefersLightStatusBar(movedBack: 1, topInset: 62))
        #expect(!SheetShield.prefersLightStatusBar(movedBack: 0.4, topInset: 62))
        // On a folded iPhone Duo the clock stands beside the page, on the sheet's white.
        #expect(!SheetShield.prefersLightStatusBar(movedBack: 1, topInset: 0))
    }

    @Test func theBarBeneathFadesAsASheetCoversIt() {
        #expect(SheetShield.barStrength(sheetBelow: 400, barHeight: 54) == 1)
        #expect(SheetShield.barStrength(sheetBelow: 24, barHeight: 54) == 0)
        let half = SheetShield.barStrength(sheetBelow: 24 + 27, barHeight: 54)
        #expect(abs(half - 0.5) < 0.01)
    }

    @Test func rowsKeepTheirMarginsInASheetAsWideAsAnIPhoneOnItsSide() {
        #expect(InterfaceLayout.maximumContentWidth >= 956)
        #expect(InterfaceLayout.readableContentWidth < InterfaceLayout.maximumContentWidth)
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
