import SwiftUI
import UIKit

/// A choice between a few options in SwiftUI content: the system's segmented control, with segments of equal width,
/// as in Safari and Settings. It follows Dynamic Type and `controlSize`, so `.controlSize(.large)` gives the taller
/// control that stands above a large button. In a bar the system draws it in the bar's own style.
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
    @Environment(\.controlSize) private var controlSize

    /// - Parameters:
    ///   - label: What the choice is about, for VoiceOver.
    ///   - fillsWidth: Whether it takes the width it is given, or only what its choices need. Not for a bar.
    public init(
        _ label: String, identifier: String, selection: Binding<Value>, choices: [Choice], fillsWidth: Bool = false
    ) {
        self.label = label
        self.identifier = identifier
        self.choices = choices
        _selection = selection
        self.fillsWidth = fillsWidth
    }

    /// A height and font of its own are no longer drawn: the control is the system's size.
    @available(*, deprecated, message: "The control is the system's size. Use controlSize(.large) for a taller one.")
    public init(
        _ label: String, identifier: String, selection: Binding<Value>, choices: [Choice],
        fillsWidth: Bool = false, height: CGFloat?, font: UIFont?
    ) {
        self.init(label, identifier: identifier, selection: selection, choices: choices, fillsWidth: fillsWidth)
    }

    public var body: some View {
        if fillsWidth {
            // One that fills its row stands in a page, never in a bar, and a page can be in a sheet that changes height.
            SteadySegmentedPicker(label: label, identifier: identifier, selection: $selection, choices: choices)
                .frame(maxWidth: .infinity)
        } else {
            // Every segment as wide as the longest choice with room on both sides of it, as in Safari, so no word
            // sits tight against its edges. Narrower only when the room is.
            SegmentRoomLayout(inset: EvenSegmentedControl.segmentInset) {
                picker
                ForEach(choices, id: \.value) { choice in
                    measure(choice).hidden()
                }
            }
        }
    }

    /// A choice drawn as the control draws it, to measure.
    @ViewBuilder private func measure(_ choice: Choice) -> some View {
        let font: Font = controlSize == .large || controlSize == .extraLarge
            ? .body.weight(.semibold) : .subheadline.weight(.semibold)
        if let symbol = choice.symbol {
            Image(systemName: symbol).font(font)
        } else {
            Text(verbatim: choice.title).font(font).fixedSize()
        }
    }

    private var picker: some View {
        Picker(label, selection: $selection) {
            ForEach(choices, id: \.value) { choice in
                Group {
                    if let symbol = choice.symbol {
                        Image(systemName: symbol).accessibilityLabel(Text(verbatim: choice.title))
                    } else {
                        Text(verbatim: choice.title)
                    }
                }
                .tag(choice.value)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .accessibilityIdentifier(identifier)
    }
}

/// Sizes a segmented picker, its first subview, from the choices measured after it: each segment the widest choice and
/// the inset on both sides.
private struct SegmentRoomLayout: Layout {
    let inset: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let picker = subviews.first else { return .zero }
        let width = width(offered: proposal.width, subviews: subviews)
        return CGSize(width: width, height: picker.sizeThatFits(ProposedViewSize(width: width, height: nil)).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let picker = subviews.first else { return }
        picker.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        for choice in subviews.dropFirst() { choice.place(at: bounds.origin, proposal: .zero) }
    }

    private func width(offered: CGFloat?, subviews: Subviews) -> CGFloat {
        let choices = subviews.dropFirst()
        let widest = choices.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let ideal = ceil((widest + inset * 2) * CGFloat(choices.count))
        guard let offered, offered.isFinite else { return ideal }
        return min(ideal, offered)
    }
}
