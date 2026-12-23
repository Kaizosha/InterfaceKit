import UIKit

/// Shared geometry for Settings-style glass rows and their surrounding copy.
///
/// Section titles and supporting descriptions align with the text inside a
/// row, not with the row's outer capsule edge.
public enum InterfaceLayout {
    /// Plain content and full-width actions share one leading and trailing guide.
    public static let contentInset: CGFloat = 24
    /// Glass rows have their own internal padding inside this outer guide.
    public static let groupedContentInset: CGFloat = 16
    public static let rowContentHorizontalInset: CGFloat = 18
    public static let rowSpacing: CGFloat = 10
    public static let sectionSpacing: CGFloat = 28
    public static let rowVerticalPadding: CGFloat = 10
    public static let rowMinimumHeight: CGFloat = 54
    /// How round a row's corners get. A row a line tall has fully round ends; one that larger text makes taller keeps
    /// these corners, so they never reach its words.
    public static let rowMaximumCornerRadius: CGFloat = 30
    public static let supportingTextTopPadding: CGFloat = 2
    public static let supportingTextSpacing: CGFloat = 6
    public static let supportingTextBottomPadding: CGFloat = 8
    /// Wider than any sheet, and than any iPhone on its side, so rows in them keep their margins from its edges and stand
    /// under its bar buttons. Only a screen as wide as an iPad's window stops here.
    public static let maximumContentWidth: CGFloat = 1000
    /// For words and choices that should stay close together, however wide the sheet.
    public static let readableContentWidth: CGFloat = 760
}

public enum InterfaceFont {
    /// A system font that follows the reader's text size.
    public static func scaled(
        _ style: UIFont.TextStyle,
        weight: UIFont.Weight = .regular,
        design: UIFontDescriptor.SystemDesign = .default
    ) -> UIFont {
        let size = UIFontDescriptor.preferredFontDescriptor(
            withTextStyle: style,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)
        ).pointSize
        var descriptor = UIFont.systemFont(ofSize: size, weight: weight).fontDescriptor
        if let designed = descriptor.withDesign(design) { descriptor = designed }
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: size))
    }
}

public extension UILabel {
    /// A multi-line label that follows the reader's text size.
    static func interface(
        _ text: String? = nil,
        font: UIFont = InterfaceFont.scaled(.body),
        color: UIColor = .label,
        alignment: NSTextAlignment = .natural
    ) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = font
        label.textColor = color
        label.textAlignment = alignment
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        return label
    }
}
