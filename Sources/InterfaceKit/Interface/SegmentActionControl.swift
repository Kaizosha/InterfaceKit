import UIKit

/// One action drawn as a segmented control whose single segment is always
/// selected. The control sits in a toolbar, where the system gives it glass
/// and its own press response: the same arrangement the Kaizōsha apps use for
/// their dock actions. It behaves, and reads to VoiceOver, as a button.
public final class SegmentActionControl: UIView, UIGestureRecognizerDelegate {
    private let bar = UIToolbar()
    private let segment = UISegmentedControl(items: [""])
    private let handler: () -> Void
    private var symbol = ""
    private var title: String?
    private var segmentWidth: NSLayoutConstraint?
    private var segmentHeight: NSLayoutConstraint?
    private var alignment: FrameAnimation?

    public init(identifier: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(frame: .zero)
        segment.selectedSegmentIndex = 0
        // A selected segment reports no change when touched again, so a tap performs the action.
        // The segment's own press gesture keeps running; the tap must never lose to it.
        let tap = UITapGestureRecognizer(target: self, action: #selector(activate))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        segment.addGestureRecognizer(tap)
        segment.translatesAutoresizingMaskIntoConstraints = false
        let width = segment.widthAnchor.constraint(equalToConstant: 44)
        let height = segment.heightAnchor.constraint(equalToConstant: 44)
        NSLayoutConstraint.activate([width, height])
        segmentWidth = width
        segmentHeight = height

        let item = UIBarButtonItem(customView: segment)
        item.hidesSharedBackground = true
        if #available(iOS 27.0, *) { item.isPaddingRemoved = true }
        let appearance = UIToolbarAppearance()
        appearance.configureWithTransparentBackground()
        bar.standardAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.compactAppearance = appearance
        bar.items = [item]
        addSubview(bar)

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityIdentifier = identifier
        registerForTraitChanges([
            UITraitPreferredContentSizeCategory.self, UITraitLegibilityWeight.self,
            UITraitDisplayScale.self, UITraitLayoutDirection.self, UITraitUserInterfaceStyle.self,
        ]) { (control: SegmentActionControl, _) in
            control.refresh()
        }
        registerForTraitChanges([UITraitVerticalSizeClass.self, UITraitHorizontalSizeClass.self]) {
            (control: SegmentActionControl, _) in
            control.keepAligned()
        }
        refresh()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func layoutSubviews() {
        super.layoutSubviews()
        segmentWidth?.constant = bounds.width
        segmentHeight?.constant = bounds.height
        bar.bounds.size = bounds.size
        bar.setNeedsLayout()
        bar.layoutIfNeeded()
        alignBar()
        keepAligned()
    }

    public override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        keepAligned()
    }

    /// Moves the toolbar so its segment fills this view exactly.
    @discardableResult
    private func alignBar() -> Bool {
        let placed = segmentFrame
        guard placed.width > 0 else { return false }
        let offset = CGPoint(x: bounds.midX - placed.midX, y: bounds.midY - placed.midY)
        guard abs(offset.x) > 0.1 || abs(offset.y) > 0.1 else { return false }
        bar.center = CGPoint(x: bar.center.x + offset.x, y: bar.center.y + offset.y)
        return true
    }

    /// A toolbar insets its items, by more near the edge of the screen and by
    /// less in landscape, and places them a moment after layout. A control in a
    /// rising or turning sheet would come to rest off its line, so this keeps
    /// it aligned until the toolbar has stood still for a few frames. A screen
    /// calls it when its own layout changes: this view's may not.
    func keepAligned() {
        guard window != nil else { return }
        var stillFrames = 0
        alignment?.cancel()
        let alignment = FrameAnimation { [weak self] elapsed in
            guard let self, self.window != nil else { return true }
            stillFrames = self.alignBar() ? 0 : stillFrames + 1
            return stillFrames >= 12 || elapsed > 2
        }
        self.alignment = alignment
        alignment.start()
    }

    /// Where the visible control is, in this view's coordinates.
    var segmentFrame: CGRect { segment.convert(segment.bounds, to: self) }

    public var isEnabled = true

    /// Draws the symbol and its title in the system's red, for what can't be undone.
    public var isDestructive = false { didSet { if isDestructive != oldValue { refresh() } } }

    public func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        true
    }

    public override var canBecomeFirstResponder: Bool { true }

    public override var keyCommands: [UIKeyCommand]? {
        [" ", "\r"].map { UIKeyCommand(input: $0, modifierFlags: [], action: #selector(activate)) }
    }

    public override func accessibilityActivate() -> Bool {
        activate()
        return true
    }

    @objc private func activate() {
        guard isEnabled else { return }
        if segment.selectedSegmentIndex != 0 { segment.selectedSegmentIndex = 0 }
        handler()
    }

    /// Shows a symbol, followed by a title when there is one.
    public func setContent(symbol: String, title: String?) {
        guard symbol != self.symbol || title != self.title else { return }
        self.symbol = symbol
        self.title = title
        refresh()
    }

    private var labelFont: UIFont {
        UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: traitCollection)
    }

    private func refresh() {
        // The system's own pill in dark; a quiet grey one in light.
        let fill: UIColor? = traitCollection.userInterfaceStyle == .dark ? nil : .systemGray5
        if segment.selectedSegmentTintColor != fill { segment.selectedSegmentTintColor = fill }
        guard !symbol.isEmpty else { return }
        UIView.performWithoutAnimation {
            if let title {
                segment.setImage(colored(labelImage(title: title)), forSegmentAt: 0)
            } else {
                let size = min(26, UIFontMetrics(forTextStyle: .body).scaledValue(for: 17, compatibleWith: traitCollection))
                let image = UIImage(
                    systemName: symbol,
                    withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: .medium)
                )
                segment.setImage(image.map(colored), forSegmentAt: 0)
            }
            if segment.selectedSegmentIndex != 0 { segment.selectedSegmentIndex = 0 }
        }
    }

    /// A segment holds a title or an image, so a symbol and its title are drawn as one image.
    private func labelImage(title: String) -> UIImage {
        let font = labelFont
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black]
        let titleSize = title.size(withAttributes: attributes)
        let glyph = UIImage(
            systemName: symbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: font.pointSize, weight: .medium)
        )?.withTintColor(.black, renderingMode: .alwaysOriginal)
        let glyphWidth = ceil(font.pointSize * 1.2)
        let spacing = ceil(font.pointSize * 0.4)
        let size = CGSize(
            width: ceil(titleSize.width) + glyphWidth + spacing,
            height: ceil(max(font.lineHeight, glyph?.size.height ?? 0))
        )
        let leftToRight = effectiveUserInterfaceLayoutDirection == .leftToRight
        let format = UIGraphicsImageRendererFormat.default()
        if traitCollection.displayScale > 0 { format.scale = traitCollection.displayScale }
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            title.draw(
                at: CGPoint(x: leftToRight ? glyphWidth + spacing : 0, y: (size.height - titleSize.height) / 2),
                withAttributes: attributes
            )
            guard let glyph else { return }
            let scale = min(1, glyphWidth / max(1, glyph.size.width))
            let width = glyph.size.width * scale
            let height = glyph.size.height * scale
            let x = (leftToRight ? 0 : ceil(titleSize.width) + spacing) + (glyphWidth - width) / 2
            glyph.draw(in: CGRect(x: x, y: (size.height - height) / 2, width: width, height: height))
        }
    }

    private func colored(_ image: UIImage) -> UIImage {
        isDestructive
            ? image.withRenderingMode(.alwaysTemplate)
                .withTintColor(.systemRed.resolvedColor(with: traitCollection), renderingMode: .alwaysOriginal)
            : image.withRenderingMode(.alwaysTemplate)
    }

    /// How wide a symbol and its title are drawn, with room on both sides.
    static func fittingWidth(of title: String, in traits: UITraitCollection) -> CGFloat {
        let font = UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: traits)
        return ceil(title.size(withAttributes: [.font: font]).width)
            + ceil(font.pointSize * 1.2) + ceil(font.pointSize * 0.4) + EvenSegmentedControl.segmentInset * 2
    }
}
