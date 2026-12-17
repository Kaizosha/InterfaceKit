import SwiftUI
import UIKit

/// The system segmented control with the same room on both sides of every
/// choice. The system's own makes every segment as wide as the next, which
/// leaves a short word adrift and a long one cramped; here a segment is as wide
/// as its words, or its symbol, and the room around each is the same.
///
/// Given more width than it needs, it shares what is left equally among them.
public final class EvenSegmentedControl: UISegmentedControl {
    /// The least room on either side of a choice.
    public static let segmentInset: CGFloat = 16

    private var appliedWidths: [CGFloat] = []

    public override init(items: [Any]?) {
        super.init(items: items)
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self, UITraitLegibilityWeight.self]) {
            (control: EvenSegmentedControl, _) in
            control.contentChanged()
        }
    }

    public override init(frame: CGRect) { super.init(frame: frame) }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// The width that gives every choice its room and no more.
    public var fittingWidth: CGFloat {
        ceil(contentWidths.reduce(0) { $0 + $1 + Self.segmentInset * 2 })
    }

    public override var intrinsicContentSize: CGSize {
        CGSize(width: fittingWidth, height: super.intrinsicContentSize.height)
    }

    public override func setTitle(_ title: String?, forSegmentAt segment: Int) {
        super.setTitle(title, forSegmentAt: segment)
        contentChanged()
    }

    public override func setImage(_ image: UIImage?, forSegmentAt segment: Int) {
        super.setImage(image, forSegmentAt: segment)
        contentChanged()
    }

    public override func setTitleTextAttributes(_ attributes: [NSAttributedString.Key: Any]?, for state: UIControl.State) {
        super.setTitleTextAttributes(attributes, for: state)
        contentChanged()
    }

    public override func layoutSubviews() {
        applyWidths()
        super.layoutSubviews()
    }

    private func contentChanged() {
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    private func applyWidths() {
        guard bounds.width > 0, numberOfSegments > 0 else { return }
        let widths = Self.widths(of: contentWidths, in: bounds.width)
        guard widths.count != appliedWidths.count || zip(widths, appliedWidths).contains(where: { abs($0 - $1) > 0.25 })
        else { return }
        appliedWidths = widths
        for (index, width) in widths.enumerated() { setWidth(width, forSegmentAt: index) }
    }

    /// Each choice's own width and an equal share of what is left. Too little
    /// room shrinks them together, so none is cut off before another.
    nonisolated static func widths(of contents: [CGFloat], in total: CGFloat) -> [CGFloat] {
        guard !contents.isEmpty else { return [] }
        let sum = contents.reduce(0, +)
        guard sum < total else { return contents.map { $0 * total / max(sum, 1) } }
        let room = (total - sum) / CGFloat(contents.count)
        return contents.map { $0 + room }
    }

    /// Measured at the heavier of the two weights, so a choice keeps its width as it is chosen.
    private var contentWidths: [CGFloat] {
        let standard = UIFont.systemFont(ofSize: UIFont.smallSystemFontSize + 1, weight: .semibold)
        let fonts = [UIControl.State.normal, .selected].map {
            titleTextAttributes(for: $0)?[.font] as? UIFont ?? standard
        }
        return (0..<numberOfSegments).map { index in
            if let image = imageForSegment(at: index) { return ceil(image.size.width) }
            let title = titleForSegment(at: index) ?? ""
            return ceil(fonts.map { title.size(withAttributes: [.font: $0]).width }.max() ?? 0)
        }
    }
}

/// A choice between a few options in SwiftUI content, with the same room on
/// both sides of each. Use it in place of a `Picker` with the segmented style.
public struct InterfaceSegmentedPicker<Value: Hashable>: View {
    /// One choice: its words, or a symbol with words for VoiceOver.
    public struct Choice: Equatable {
        public let value: Value
        public let title: String
        public let symbol: String?

        public init(_ title: String, symbol: String? = nil, value: Value) {
            self.title = title
            self.symbol = symbol
            self.value = value
        }
    }

    private let label: String
    private let identifier: String
    private let choices: [Choice]
    @Binding private var selection: Value
    private let fillsWidth: Bool
    private let height: CGFloat?
    private let font: UIFont?

    /// - Parameters:
    ///   - label: What the choice is about, for VoiceOver.
    ///   - fillsWidth: Whether it takes the width it is given, or only what its choices need.
    ///   - height: A height of its own, for a choice that stands above a large button.
    ///   - font: A font of its own. Scale it with `InterfaceFont` or `UIFontMetrics`.
    public init(
        _ label: String, identifier: String, selection: Binding<Value>, choices: [Choice],
        fillsWidth: Bool = false, height: CGFloat? = nil, font: UIFont? = nil
    ) {
        self.label = label
        self.identifier = identifier
        self.choices = choices
        _selection = selection
        self.fillsWidth = fillsWidth
        self.height = height
        self.font = font
    }

    public var body: some View {
        Control(
            label: label, identifier: identifier, choices: choices, selection: $selection,
            fillsWidth: fillsWidth, height: height, font: font
        )
    }

    private struct Control: UIViewRepresentable {
        let label: String
        let identifier: String
        let choices: [Choice]
        @Binding var selection: Value
        let fillsWidth: Bool
        let height: CGFloat?
        let font: UIFont?

        func makeCoordinator() -> Coordinator { Coordinator(self) }

        func makeUIView(context: Context) -> EvenSegmentedControl {
            let control = EvenSegmentedControl(items: [])
            control.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
            return control
        }

        func updateUIView(_ control: EvenSegmentedControl, context: Context) {
            let coordinator = context.coordinator
            coordinator.control = self
            let category = context.environment.dynamicTypeSize
            if coordinator.shown != choices || coordinator.category != category {
                coordinator.shown = choices
                coordinator.category = category
                UIView.performWithoutAnimation {
                    control.removeAllSegments()
                    for (index, choice) in choices.enumerated() {
                        if let symbol = choice.symbol {
                            let image = UIImage(systemName: symbol)
                            image?.accessibilityLabel = choice.title
                            control.insertSegment(with: image, at: index, animated: false)
                        } else {
                            control.insertSegment(withTitle: choice.title, at: index, animated: false)
                        }
                    }
                    if let font {
                        control.setTitleTextAttributes([.font: font], for: .normal)
                        control.setTitleTextAttributes([.font: font], for: .selected)
                    }
                }
            }
            let index = choices.firstIndex { $0.value == selection } ?? UISegmentedControl.noSegment
            if control.selectedSegmentIndex != index { control.selectedSegmentIndex = index }
            control.isEnabled = context.environment.isEnabled
            control.accessibilityIdentifier = identifier
            control.accessibilityLabel = label
            control.accessibilityValue = choices.first { $0.value == selection }?.title
        }

        func sizeThatFits(_ proposal: ProposedViewSize, uiView: EvenSegmentedControl, context: Context) -> CGSize? {
            let size = uiView.intrinsicContentSize
            let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
            let width = fillsWidth ? offered ?? size.width : min(size.width, max(offered ?? size.width, 1))
            return CGSize(width: width, height: height ?? size.height)
        }

        @MainActor final class Coordinator: NSObject {
            var control: Control
            var shown: [Choice] = []
            var category: DynamicTypeSize?

            init(_ control: Control) { self.control = control }

            @objc func changed(_ sender: UISegmentedControl) {
                guard control.choices.indices.contains(sender.selectedSegmentIndex) else { return }
                control.selection = control.choices[sender.selectedSegmentIndex].value
            }
        }
    }
}
