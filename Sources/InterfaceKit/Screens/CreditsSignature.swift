import SwiftUI
import UIKit

/// A name signed at the end of Credits. It stays blank until it comes into
/// view, then writes itself in with Metal ink that lies fresh before it dries.
///
/// Kon's own name, "kon", is drawn in Kon's hand: the `kaizoshaHandwriting`
/// shader follows the pen along `KaizoshaHandwriting`'s strokes, in the order
/// and at the pace they were written. Any other name is set in a script, and
/// the `kaizoshaSignatureInk` shader writes it in behind a nib that crosses it.
///
/// The signature can be pulled: it stays in its place and stretches toward
/// the finger like elastic, and springs back when let go.
final class CreditsSignatureView: UIView, UIGestureRecognizerDelegate {
    /// The script any other name is set in, with a serif italic if it is ever missing.
    static let fontName = "SnellRoundhand"
    /// How long the nib takes to cross a name set in the script.
    static let writingDuration: TimeInterval = 1.5
    /// How long Kon's pen takes to sign: quickly, as a signature is dashed off.
    static let handwritingDuration: TimeInterval = 1.2
    /// How long the ink stays fresh once the name is written.
    static let dryingDuration: TimeInterval = 1.1

    private let model = Model()
    private let host: UIHostingController<Content>
    private(set) var hasRevealed = false
    private let haptics = KaizoshaLogoHapticDriver()
    private var dragTranslation = CGSize.zero
    private var dragVelocity = CGSize.zero
    private var animation: FrameAnimation?

    init(signature: String) {
        model.text = signature
        model.isHandwritten = signature.lowercased() == KaizoshaHandwriting.name
        host = UIHostingController(rootView: Content(model: model))
        super.init(frame: .zero)
        backgroundColor = .clear
        isAccessibilityElement = true
        accessibilityLabel = signature
        accessibilityTraits = .staticText

        host.sizingOptions = [.intrinsicContentSize]
        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        host.view.isOpaque = false
        host.view.isUserInteractionEnabled = false
        host.view.accessibilityElementsHidden = true
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: topAnchor),
            host.view.bottomAnchor.constraint(equalTo: bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])

        let pan = ImmediatePanGestureRecognizer(target: self, action: #selector(dragged(_:)))
        pan.delegate = self
        addGestureRecognizer(pan)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            animation?.cancel()
            animation = nil
            haptics.invalidate()
            dragTranslation = .zero
            dragVelocity = .zero
            host.view.transform = .identity
            host.willMove(toParent: nil)
            host.removeFromParent()
        } else if host.parent == nil, let parent = nearestViewController {
            parent.addChild(host)
            host.didMove(toParent: parent)
        }
    }

    func applyFont(compatibleWith traits: UITraitCollection) {
        model.font = Self.font(compatibleWith: traits)
    }

    static func font(compatibleWith traits: UITraitCollection) -> UIFont {
        let base: UIFont
        if let script = UIFont(name: fontName, size: 42) {
            base = script
        } else {
            let serif = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .largeTitle)
                .withDesign(.serif)?.withSymbolicTraits(.traitItalic)
            base = serif.map { UIFont(descriptor: $0, size: 34) } ?? .italicSystemFont(ofSize: 34)
        }
        return UIFontMetrics(forTextStyle: .title1).scaledFont(for: base, maximumPointSize: 76, compatibleWith: traits)
    }

    /// Writes the name in, or shows it at once, dry, when `animated` is false.
    func reveal(animated: Bool) {
        guard !hasRevealed else { return }
        hasRevealed = true
        guard animated else {
            model.phase = .written
            return
        }
        model.phase = .writing(since: .now)
        let writing = model.isHandwritten ? Self.handwritingDuration : Self.writingDuration
        DispatchQueue.main.asyncAfter(deadline: .now() + writing + Self.dryingDuration) { [weak self] in
            self?.model.phase = .written
        }
    }

    private var nearestViewController: UIViewController? {
        var responder = next
        while let current = responder {
            if let controller = current as? UIViewController { return controller }
            responder = current.next
        }
        return nil
    }

    // MARK: Dragging

    @objc private func dragged(_ recognizer: UIPanGestureRecognizer) {
        let point = recognizer.translation(in: window)
        let speed = recognizer.velocity(in: window)
        let translation = CGSize(width: point.x, height: point.y)
        let velocity = CGSize(width: speed.x, height: speed.y)
        let location = recognizer.location(in: window)
        switch recognizer.state {
        case .began, .changed:
            animation?.cancel()
            animation = nil
            haptics.dragChanged(translation: translation, velocity: velocity, location: location)
            dragTranslation = translation
            dragVelocity = velocity
            applyDrag()
        case .ended, .cancelled, .failed:
            let releaseDistance = KaizoshaLogoDragPolicy.magnitude(of: translation)
            haptics.dragEnded(
                translation: translation,
                velocity: velocity,
                location: location,
                completion: recognizer.state == .ended
                    && releaseDistance >= KaizoshaLogoInteractionPolicy.minimumReleaseFeedbackDistance
                    ? .returnedToAnchor
                    : .cancelled
            )
            springBack(translation: dragTranslation, velocity: dragVelocity)
        default:
            break
        }
    }

    /// Back to its length with the mark's spring, or quickly with Reduce Motion.
    private func springBack(translation: CGSize, velocity: CGSize) {
        let progress: (Double) -> Double
        let duration: Double
        if UIAccessibility.isReduceMotionEnabled {
            duration = 0.16
            progress = { MotionCurve.easeOut($0 / 0.16) }
        } else {
            let spring = MotionCurve.spring(
                stiffness: 155,
                damping: 12.5,
                initialVelocity: Double(KaizoshaLogoDragPolicy.springInitialVelocity(
                    translation: translation, velocity: velocity
                ))
            )
            progress = spring.progress
            duration = spring.settlingDuration
        }
        animation?.cancel()
        let animation = FrameAnimation { [weak self] elapsed in
            guard let self else { return true }
            let finished = elapsed >= duration
            let remaining = finished ? 0 : CGFloat(1 - progress(elapsed))
            self.dragTranslation = CGSize(width: translation.width * remaining, height: translation.height * remaining)
            self.dragVelocity = CGSize(width: velocity.width * remaining, height: velocity.height * remaining)
            self.applyDrag()
            if finished { self.animation = nil }
            return finished
        }
        self.animation = animation
        animation.start()
    }

    /// The written name stays where it is and stretches toward the finger, as
    /// elastic would: the edge away from the pull holds its place, the edge
    /// toward it reaches out, ever more slowly, and the name thins a little
    /// across the pull. It never leaves its place.
    private func applyDrag() {
        let distance = KaizoshaLogoDragPolicy.magnitude(of: dragTranslation)
        guard distance > 0.5 else { host.view.transform = .identity; return }
        let along = CGVector(dx: dragTranslation.width / distance, dy: dragTranslation.height / distance)
        let reach = UIAccessibility.isReduceMotionEnabled ? Self.reducedStretch : Self.longestStretch
        // A spring that overshoots pulls the other way for a moment, so the stretch keeps its sign.
        let stretch = reach * (1 - exp(-distance / Self.stretchDistance))
        let angle = atan2(along.dy, along.dx)
        let size = host.view.bounds.size
        let halfLength = abs(along.dx) * size.width / 2 + abs(along.dy) * size.height / 2
        // Grown about its center, the name is moved on by as much, so its far edge holds still.
        host.view.transform = CGAffineTransform(
            translationX: along.dx * halfLength * stretch, y: along.dy * halfLength * stretch
        )
        .rotated(by: angle)
        .scaledBy(x: 1 + stretch, y: 1 - stretch * Self.thinning)
        .rotated(by: -angle)
    }

    /// How far the name can stretch, against its length along the pull.
    private static let longestStretch: CGFloat = 0.3
    private static let reducedStretch: CGFloat = 0.05
    /// How far the finger travels for the stretch to reach most of the way.
    private static let stretchDistance: CGFloat = 170
    /// How much thinner the name grows across the pull as it stretches.
    private static let thinning: CGFloat = 0.35

    /// The signature takes a drag that starts on it before the page scrolls.
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
        gestureRecognizer is UIPanGestureRecognizer && other.view is UIScrollView
    }

    @Observable
    final class Model {
        enum Phase: Equatable {
            case blank
            case writing(since: Date)
            case written
        }

        var text = ""
        var isHandwritten = false
        var font = UIFont.systemFont(ofSize: 34)
        var phase = Phase.blank
    }

    /// Where the nib is and how dry the ink is, a given time into the writing.
    nonisolated static func ink(at elapsed: TimeInterval) -> (progress: Double, drying: Double) {
        let writing = min(max(elapsed / writingDuration, 0), 1)
        // A pen starts gently, keeps an even pace, and lifts softly at the end.
        let progress = MotionCurve.bezier(0.42, 0, 0.36, 1)(writing)
        let drying = min(max((elapsed - writingDuration * 0.7) / dryingDuration, 0), 1)
        return (progress, drying)
    }

    /// How much of Kon's signature is inked, and how dry, a given time into the signing.
    nonisolated static func handwriting(at elapsed: TimeInterval) -> (drawn: CGFloat, drying: Double) {
        let drawn = KaizoshaHandwriting.drawnLength(at: elapsed / handwritingDuration)
        let drying = min(max((elapsed - handwritingDuration * 0.75) / dryingDuration, 0), 1)
        return (drawn, drying)
    }

    struct Content: View {
        let model: Model
        @Environment(\.displayScale) private var displayScale

        var body: some View {
            if model.isHandwritten {
                handwriting
            } else {
                script
            }
        }

        /// Kon's hand, about twice as tall as the script's letters so its loops have room.
        private var handwriting: some View {
            let box = KaizoshaHandwriting.box
            let height = model.font.pointSize * 2
            let size = CGSize(width: height * box.width / box.height, height: height)
            return TimelineView(.animation(paused: !isWriting)) { context in
                let pen = penState(at: context.date)
                Rectangle()
                    .fill(Color.white)
                    .frame(width: size.width, height: size.height)
                    .colorEffect(
                        ShaderLibrary.bundle(.module).kaizoshaHandwriting(
                            .float2(size),
                            .float2(box),
                            .floatArray(KaizoshaHandwriting.shaderPoints),
                            .float(Float(pen.drawn)),
                            .float(Float(pen.drying)),
                            .color(Color(uiColor: .label)),
                            .float(Float(displayScale))
                        )
                    )
            }
        }

        private func penState(at date: Date) -> (drawn: CGFloat, drying: Double) {
            switch model.phase {
            case .blank: return (0, 0)
            case .written: return (KaizoshaHandwriting.totalLength + 1, 1)
            case .writing(let since): return CreditsSignatureView.handwriting(at: date.timeIntervalSince(since))
            }
        }

        @ViewBuilder private var script: some View {
            let size = model.font.pointSize
            // A script's swashes reach past the box its letters measure.
            let room = EdgeInsets(top: size * 0.12, leading: size * 0.3, bottom: size * 0.22, trailing: size * 0.3)
            TimelineView(.animation(paused: !isWriting)) { context in
                let ink = inkState(at: context.date)
                Text(verbatim: model.text)
                    .font(Font(model.font as CTFont))
                    .lineLimit(1)
                    .fixedSize()
                    .padding(room)
                    .visualEffect { content, proxy in
                        content.layerEffect(
                            ShaderLibrary.bundle(.module).kaizoshaSignatureInk(
                                .float2(proxy.size),
                                .float(ink.progress),
                                .float(ink.drying),
                                .color(Color(uiColor: .label))
                            ),
                            maxSampleOffset: CGSize(width: 2, height: 2)
                        )
                    }
            }
        }

        private var isWriting: Bool {
            if case .writing = model.phase { return true }
            return false
        }

        private func inkState(at date: Date) -> (progress: Double, drying: Double) {
            switch model.phase {
            case .blank: return (0, 0)
            case .written: return (1, 1)
            case .writing(let since): return CreditsSignatureView.ink(at: date.timeIntervalSince(since))
            }
        }
    }
}

/// The line at the foot of Credits, set in small, widely spaced capitals.
enum CreditsFooter {
    static func displayText(_ footer: String, locale: Locale = .current) -> String {
        footer.uppercased(with: locale)
    }

    @MainActor
    static func attributedText(for footer: String, compatibleWith traits: UITraitCollection) -> NSAttributedString {
        let size = UIFont.preferredFont(forTextStyle: .caption1, compatibleWith: traits).pointSize
        let font = UIFont.monospacedSystemFont(ofSize: size, weight: .medium)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = 4
        return NSAttributedString(string: displayText(footer), attributes: [
            .font: font,
            .kern: size * 0.22,
            .foregroundColor: UIColor.secondaryLabel,
            .paragraphStyle: paragraph,
        ])
    }
}
