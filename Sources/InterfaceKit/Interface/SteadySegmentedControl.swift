import SwiftUI
import UIKit

/// The system segmented control, with words that stay out of any animation around it.
///
/// Whenever its text or its look is set again, the system makes its labels anew when it next lays them out. In a sheet
/// on its way to another height that layout is part of the sheet's animation, and every word shrinks to nothing and
/// grows back. Here they are simply there. The chosen segment still slides, which the system animates by itself.
final class SteadySegmentedControl: UISegmentedControl {
    override func layoutSubviews() {
        UIView.performWithoutAnimation {
            super.layoutSubviews()
            // The segments lay out their own labels, in a pass of their own that would be animated again.
            for view in subviews { view.layoutIfNeeded() }
        }
    }
}

/// `SteadySegmentedControl` for `InterfaceSegmentedPicker`, at the heights the system gives its own in SwiftUI.
struct SteadySegmentedPicker<Value: Hashable>: UIViewRepresentable {
    let label: String
    let identifier: String
    @Binding var selection: Value
    let choices: [InterfaceSegmentedPicker<Value>.Choice]

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> SteadySegmentedControl {
        let control = SteadySegmentedControl()
        control.addTarget(context.coordinator, action: #selector(Coordinator.choose), for: .valueChanged)
        control.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return control
    }

    func updateUIView(_ control: SteadySegmentedControl, context: Context) {
        let coordinator = context.coordinator
        coordinator.picker = self
        if coordinator.shown != choices {
            coordinator.shown = choices
            control.removeAllSegments()
            for (index, choice) in choices.enumerated() {
                if let symbol = choice.symbol, let image = UIImage(systemName: symbol) {
                    image.accessibilityLabel = choice.title
                    control.insertSegment(with: image, at: index, animated: false)
                } else {
                    control.insertSegment(withTitle: choice.title, at: index, animated: false)
                }
            }
        }
        let index = choices.firstIndex { $0.value == selection } ?? UISegmentedControl.noSegment
        if control.selectedSegmentIndex != index { control.selectedSegmentIndex = index }
        if control.isEnabled != context.environment.isEnabled { control.isEnabled = context.environment.isEnabled }
        control.accessibilityLabel = label
        control.accessibilityIdentifier = identifier
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: SteadySegmentedControl, context: Context) -> CGSize? {
        let isLarge = context.environment.controlSize == .large || context.environment.controlSize == .extraLarge
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? uiView.intrinsicContentSize.width
        return CGSize(width: width, height: isLarge ? Self.largeHeight : Self.height)
    }

    private static var height: CGFloat { 32 }
    private static var largeHeight: CGFloat { 49 }

    @MainActor
    final class Coordinator: NSObject {
        var picker: SteadySegmentedPicker
        var shown: [InterfaceSegmentedPicker<Value>.Choice] = []

        init(_ picker: SteadySegmentedPicker) { self.picker = picker }

        @objc func choose(_ control: UISegmentedControl) {
            guard shown.indices.contains(control.selectedSegmentIndex) else { return }
            picker.selection = shown[control.selectedSegmentIndex].value
        }
    }
}
