import SwiftUI
import UIKit

/// `SegmentActionControl` in SwiftUI content: one action, a symbol and its
/// words, drawn as a segmented control whose single segment is always selected.
/// It fills the width it is given, and asks for at least what its words need.
public struct InterfaceSegmentAction: View {
    /// The least height of the action, before text grows.
    public static let minimumHeight: CGFloat = 54

    private let title: String
    private let symbol: String
    private let role: ButtonRole?
    private let identifier: String
    private let action: () -> Void

    public init(_ title: String, symbol: String, role: ButtonRole? = nil, identifier: String, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.role = role
        self.identifier = identifier
        self.action = action
    }

    public var body: some View {
        Control(title: title, symbol: symbol, isDestructive: role == .destructive, identifier: identifier, action: action)
    }

    private struct Control: UIViewRepresentable {
        let title: String
        let symbol: String
        let isDestructive: Bool
        let identifier: String
        let action: () -> Void

        func makeCoordinator() -> Coordinator { Coordinator() }

        func makeUIView(context: Context) -> SegmentActionControl {
            SegmentActionControl(identifier: identifier) { [coordinator = context.coordinator] in coordinator.action() }
        }

        func updateUIView(_ control: SegmentActionControl, context: Context) {
            context.coordinator.action = action
            control.isDestructive = isDestructive
            control.setContent(symbol: symbol, title: title)
            control.isEnabled = context.environment.isEnabled
            control.accessibilityLabel = title
        }

        func sizeThatFits(_ proposal: ProposedViewSize, uiView: SegmentActionControl, context: Context) -> CGSize? {
            let least = SegmentActionControl.fittingWidth(of: title, in: uiView.traitCollection)
            let width = max(least, proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? least)
            let font = UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: uiView.traitCollection)
            return CGSize(width: width, height: max(InterfaceSegmentAction.minimumHeight, ceil(font.lineHeight) + 24))
        }

        @MainActor final class Coordinator { var action: () -> Void = {} }
    }
}
