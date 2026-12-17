import InterfaceKit
import SwiftUI
import UIKit

/// The Kaizōsha mark on its own.
final class LogoViewController: SettingsPageViewController {
    private let logo = KaizoshaLogoView()
    private let emblem = KaizoshaLogoView(
        size: CGSize(width: ExampleEmblem.side, height: ExampleEmblem.side), label: "Example Emblem", identifier: "logo.emblem"
    ) { ExampleEmblem() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Kaizōsha Logo"
        navigationItem.largeTitleDisplayMode = .never
        scrollView.accessibilityIdentifier = "logo.content"

        logo.mark.accessibilityIdentifier = "logo.mark"
        logo.onOpenCredits = { [weak self] mark in
            self?.presentInterfaceSheet(root: CreditsViewController(content: KaizoshaExample.credits, from: mark))
        }
        contentStack.addArrangedSubview(logo)

        let haptics = GlassSwitchRow(title: "Haptics", identifier: "logo.haptics") { isOn in
            InterfaceHaptics.setEnabled(isOn, for: .logo)
        }
        haptics.isOn = InterfaceHaptics.isEnabled(.logo)
        contentStack.addArrangedSubview(SettingsSectionView(title: "KaizoshaLogoView", rows: [
            SupportingTextView("Drag the mark and it stretches like gel, then springs back. Tilt your device to move the light across the glass. Press and hold to open Credits; the mark travels into the sheet."),
            haptics,
        ]))

        let still = KaizoshaMarkView()
        still.castsShadow = false
        still.isAccessibilityElement = true
        still.accessibilityLabel = KaizoshaBrand.name
        still.accessibilityTraits = .image
        still.accessibilityIdentifier = "logo.still"
        let holder = UIStackView(arrangedSubviews: [still])
        holder.axis = .vertical
        holder.alignment = .center
        holder.isLayoutMarginsRelativeArrangement = true
        holder.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 24, leading: 0, bottom: 24, trailing: 0)
        contentStack.addArrangedSubview(SettingsSectionView(title: "KaizoshaMarkView", rows: [
            SupportingTextView("The same artwork with no gestures or motion, for places where the mark should only be seen."),
            holder,
        ]))

        emblem.heightAnchor.constraint(equalToConstant: ExampleEmblem.side + 64).isActive = true
        contentStack.addArrangedSubview(SettingsSectionView(title: "An App's Emblem", rows: [
            emblem,
            SupportingTextView("KaizoshaLogoView can draw an app's own emblem with the mark's glass, light and pull. KaizoshaMarkArtwork badges it: solid when small, as here, or in the mark's own glass when there is room."),
        ]))
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        logo.updateVisibility(in: scrollView)
        emblem.updateVisibility(in: scrollView)
    }

    override func scrollViewDidScroll(_ scrollView: UIScrollView) {
        logo.updateVisibility(in: scrollView)
        emblem.updateVisibility(in: scrollView)
    }
}

/// An app icon drawn in SwiftUI, with the Kaizōsha mark at its corner.
private struct ExampleEmblem: View {
    static let side: CGFloat = 96

    var body: some View {
        RoundedRectangle(cornerRadius: Self.side * 0.225, style: .continuous)
            .fill(LinearGradient(colors: [Color(white: 0.94), Color(white: 0.66)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(size: Self.side * 0.38, weight: .semibold))
                    .foregroundStyle(.black.opacity(0.78))
            }
            .overlay(alignment: .bottomTrailing) {
                KaizoshaMarkArtwork(height: Self.side * 0.16)
                    .padding(Self.side * 0.05)
                    .background(.white, in: .circle)
                    .padding(Self.side * 0.05)
            }
            .frame(width: Self.side, height: Self.side)
    }
}
