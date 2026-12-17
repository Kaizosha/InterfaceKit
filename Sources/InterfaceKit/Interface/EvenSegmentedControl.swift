import SwiftUI
import UIKit

/// The system segmented control with each segment as wide as its words, or its
/// symbol, and the same room around each, for choices whose words differ a lot
/// in length. The kit's own controls use the system's equal segments, as Safari
/// and Settings do; reach for this only where that leaves a word cramped.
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
