import SafariServices
import UIKit

/// Shows a web page inside a kit sheet.
public final class SafariSheetViewController: SheetViewController {
    private let url: URL

    public init(url: URL) {
        self.url = url
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        let safari = SFSafariViewController(url: url)
        safari.dismissButtonStyle = .close
        addChild(safari)
        safari.view.frame = view.bounds
        safari.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(safari.view)
        safari.didMove(toParent: self)
    }
}
