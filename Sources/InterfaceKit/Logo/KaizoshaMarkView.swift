import Observation
import SwiftUI
import UIKit

/// The illuminated Kaizōsha mark as a UIKit view: three system-glass pillars
/// above 改造社, finished by Metal refraction, elastic and singularity shaders.
///
/// This view only draws the mark. Use `KaizoshaLogoView` for the mark that
/// follows a drag, catches the light as the device tilts and opens Credits.
public final class KaizoshaMarkView: UIView {
    /// Everything that changes how the mark's material is drawn.
    struct Material: Equatable {
        var lightDirection = KaizoshaLogoLightPolicy.fallbackDirection
        var sheetProgress: CGFloat = 0
        var sheetVelocity: CGFloat = 0
        var interaction = KaizoshaLogoInteractionPolicy.presentation(
            translation: .zero, velocity: .zero, reduceMotion: false
        )
        var reduceMotion = false
        var reduceTransparency = false
        var castsShadow = true
    }

    /// How the finished mark is scaled, tilted and faded.
    struct Pose: Equatable {
        var scaleX: CGFloat = 1
        var scaleY: CGFloat = 1
        var sheetTiltDegrees: Double = 0
        var sheetPerspective = KaizoshaLaunchLogoMotionPolicy.sheetPerspective
        var interactionPerspective = KaizoshaLaunchLogoMotionPolicy.interactionPerspective
        var blurRadius: CGFloat = 0
        var opacity: Double = 1
    }

    /// The size the mark is always drawn at.
    public static let artworkSize = CGSize(
        width: KaizoshaLogoArtworkLayout.artworkWidth,
        height: KaizoshaLogoArtworkLayout.artworkHeight
    )

    /// Room around the artwork for material that the shaders pull outward.
    private static let margin: CGFloat = 120

    /// Whether the mark casts a soft shadow on what is behind it.
    public var castsShadow: Bool {
        get { material.castsShadow }
        set { material.castsShadow = newValue }
    }

    var material: Material {
        get { model.material }
        set { if newValue != model.material { model.material = newValue } }
    }

    var pose: Pose {
        get { model.pose }
        set { if newValue != model.pose { model.pose = newValue } }
    }

    private let model = Model()
    private let host: UIHostingController<Content>
    /// The size this view's artwork is drawn at: the mark's, or an emblem's own.
    let size: CGSize

    public override convenience init(frame: CGRect) { self.init(origin: frame.origin, size: Self.artworkSize, artwork: nil) }

    /// Draws `artwork` with the mark's material.
    init(origin: CGPoint = .zero, size: CGSize, artwork: AnyView?) {
        self.size = size
        KaizoshaGlassShaders.prepare()
        model.material.reduceMotion = UIAccessibility.isReduceMotionEnabled
        model.material.reduceTransparency = UIAccessibility.isReduceTransparencyEnabled
        host = UIHostingController(rootView: Content(model: model, artwork: artwork))
        super.init(frame: CGRect(origin: origin, size: size))
        isOpaque = false
        backgroundColor = .clear
        clipsToBounds = false

        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        host.view.isOpaque = false
        host.view.isUserInteractionEnabled = false
        host.view.isAccessibilityElement = false
        host.view.accessibilityElementsHidden = true
        addSubview(host.view)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override var intrinsicContentSize: CGSize { size }

    public override func layoutSubviews() {
        super.layoutSubviews()
        host.view.frame = bounds.insetBy(dx: -Self.margin, dy: -Self.margin)
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            host.willMove(toParent: nil)
            host.removeFromParent()
        } else if host.parent == nil, let parent = nearestViewController {
            parent.addChild(host)
            host.didMove(toParent: parent)
        }
    }

    /// The controller whose view the mark is in. In a navigation bar or a tab
    /// bar that is the bar's own controller, which takes every child for a
    /// screen of its own, so the mark stays without a parent there.
    private var nearestViewController: UIViewController? {
        var responder = next
        while let current = responder {
            if let controller = current as? UIViewController {
                let keepsScreens = controller is UINavigationController || controller is UITabBarController
                    || controller is UISplitViewController || controller is UIPageViewController
                return keepsScreens ? nil : controller
            }
            responder = current.next
        }
        return nil
    }

    @Observable
    final class Model {
        var material = Material()
        var pose = Pose()
    }

    struct Content: View {
        let model: Model
        let artwork: AnyView?

        var body: some View {
            let material = model.material
            let pose = model.pose
            let interaction = material.interaction
            KaizoshaGlassMark(
                artwork: artwork,
                lightDirection: material.lightDirection,
                sheetProgress: material.sheetProgress,
                sheetVelocity: material.sheetVelocity,
                interaction: interaction,
                reduceMotion: material.reduceMotion,
                reduceTransparency: material.reduceTransparency,
                castsShadow: material.castsShadow
            )
            .scaleEffect(x: pose.scaleX, y: pose.scaleY, anchor: .center)
            .rotation3DEffect(
                .degrees(pose.sheetTiltDegrees),
                axis: (x: 0, y: 1, z: 0),
                perspective: pose.sheetPerspective
            )
            .rotation3DEffect(
                .degrees(interaction.tiltDegrees),
                axis: (x: -interaction.direction.dy * 0.42, y: interaction.direction.dx, z: 0),
                perspective: pose.interactionPerspective
            )
            .blur(radius: pose.blurRadius)
            .opacity(pose.opacity)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // A logo is never mirrored, whichever way the reader's language runs.
            .environment(\.layoutDirection, .leftToRight)
        }
    }
}
