import KaizoshaInterfaceKit
import UIKit

/// The Kaizōsha mark on its own.
final class LogoViewController: SettingsPageViewController {
    private let logo = KaizoshaLogoView()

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
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        logo.updateVisibility(in: scrollView)
    }

    override func scrollViewDidScroll(_ scrollView: UIScrollView) {
        logo.updateVisibility(in: scrollView)
    }
}
