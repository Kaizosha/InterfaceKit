import UIKit

/// Where kit sheets stand when they open above Start, for each way Start can
/// stand. Set it on `LaunchViewController.sheetPlacement`; it starts at
/// `.standard`, and the sheets already open move as soon as it changes.
///
/// ```swift
/// launch.sheetPlacement = .standard                // the default
/// launch.sheetPlacement.regular = .form            // a centered form on an iPad
/// launch.sheetPlacement = .always(.page)           // a normal page sheet in every window
/// ```
public struct SheetPlacement: Equatable, Sendable {
    /// How a sheet stands.
    public enum Style: String, Equatable, Sendable, CaseIterable {
        /// Exactly where the sheet beneath stands, at the same edge and size,
        /// leaving what is behind it undimmed: rising from the bottom while
        /// Start is beneath the mark, at Start's side across a fold. On an
        /// iPhone on its side it fills the screen, as Start does.
        case withStart
        /// A normal page sheet: centered on iPad, stretched to the readable
        /// width and nearly the full height, dimming what is behind it. In a
        /// compact window it rises from the bottom; on an iPhone on its side
        /// it fills the window, as sheets there do.
        case page
        /// A centered form, smaller than a page, dimming what is behind it.
        /// In a compact window it rises from the bottom.
        case form
        /// At the trailing edge, the right in English, the full height of the
        /// window and as wide as Start is beside the mark: half the window, or
        /// one side of the fold. Leaves the mark undimmed. Sheets stand at an
        /// edge from iOS 27; before that this is a page.
        case trailing
        /// At the leading edge, as `trailing` is at the trailing one.
        case leading
    }

    /// Start beneath the mark in a compact-width window: an iPhone, a folded
    /// iPhone Duo, or a narrow iPad window, upright or on its side.
    public var compact: Style
    /// Start beneath the mark in a regular-width window: an iPad, an unfolded
    /// iPhone Duo, or a large iPhone on its side.
    public var regular: Style
    /// No longer used: Start stays beneath the mark in a window wider than it
    /// is tall, so sheets there follow `compact` or `regular`. Kept so code
    /// that sets it still builds.
    public var beside: Style
    /// Start beside the mark on one side of a fold: an iPhone Duo partly
    /// open, from iOS 27.1.
    public var folded: Style

    public init(
        compact: Style = .withStart, regular: Style = .page, beside: Style = .page, folded: Style = .trailing
    ) {
        self.compact = compact
        self.regular = regular
        self.beside = beside
        self.folded = folded
    }

    /// A sheet opens normally: rising from the bottom of an iPhone where Start
    /// does, filling the screen of an iPhone on its side, and as a centered
    /// page on an iPad or an unfolded iPhone Duo, upright or on its side. Only
    /// while the device is partly folded does it stand at the right, where
    /// Start stands, clear of the fold.
    public static let standard = SheetPlacement()

    /// The same style in every window.
    public static func always(_ style: Style) -> SheetPlacement {
        SheetPlacement(compact: style, regular: style, beside: style, folded: style)
    }

    /// The style for a window.
    func style(in window: SheetWindow) -> Style {
        switch window.kind {
        case .compact: compact
        case .regular: regular
        case .beside: beside
        case .folded: folded
        }
    }
}

/// The window a sheet opens in, as far as placement cares.
struct SheetWindow: Equatable {
    enum Kind: Equatable { case compact, regular, beside, folded }
    var kind: Kind
    /// The room for a sheet at each edge: up to the fold, or half the window.
    var leadingRoom: CGSize
    var trailingRoom: CGSize

    init(kind: Kind, leadingRoom: CGSize, trailingRoom: CGSize) {
        self.kind = kind
        self.leadingRoom = leadingRoom
        self.trailingRoom = trailingRoom
    }

    /// Where Start does not decide, a window is compact or regular by its width.
    init(view: UIView?) {
        let size = view?.window?.bounds.size ?? view?.bounds.size ?? .zero
        let half = CGSize(width: size.width / 2, height: size.height)
        let regular = view?.window?.traitCollection.horizontalSizeClass == .regular
        self.init(kind: regular ? .regular : .compact, leadingRoom: half, trailingRoom: half)
    }
}

extension UISheetPresentationController {
    /// Opens above `below` and leaves it at its size instead of shrinking it
    /// back, standing as `style` says.
    func stand(over below: UISheetPresentationController, as style: SheetPlacement.Style, in window: SheetWindow) {
        switch style {
        case .withStart:
            if #available(iOS 27.0, *) { preferredPlacement = below.preferredPlacement }
            prefersPageSizing = below.prefersPageSizing
            // On an iPhone on its side it fills the screen, as a normal sheet does.
            prefersEdgeAttachedInCompactHeight = below.prefersEdgeAttachedInCompactHeight
            widthFollowsPreferredContentSizeWhenEdgeAttached = below.widthFollowsPreferredContentSizeWhenEdgeAttached
            presentedViewController.preferredContentSize = below.widthFollowsPreferredContentSizeWhenEdgeAttached
                ? below.presentedViewController.preferredContentSize
                : .zero
            largestUndimmedDetentIdentifier = .large
        case .leading, .trailing:
            guard #available(iOS 27.0, *) else { return stand(over: below, as: .page, in: window) }
            preferredPlacement = style == .leading ? .leading : .trailing
            prefersPageSizing = false
            // A window short of height would otherwise fill the screen with the sheet.
            prefersEdgeAttachedInCompactHeight = true
            widthFollowsPreferredContentSizeWhenEdgeAttached = true
            presentedViewController.preferredContentSize = style == .leading ? window.leadingRoom : window.trailingRoom
            largestUndimmedDetentIdentifier = .large
        case .page, .form:
            if #available(iOS 27.0, *) { preferredPlacement = .automatic }
            prefersPageSizing = style == .page
            // On an iPhone on its side it fills the screen, as a normal sheet does.
            prefersEdgeAttachedInCompactHeight = false
            widthFollowsPreferredContentSizeWhenEdgeAttached = false
            presentedViewController.preferredContentSize = .zero
            largestUndimmedDetentIdentifier = .large
        }
    }
}
