import UIKit

/// Native window geometry for one Start presentation. The inset threshold is a
/// layout heuristic, not a hardware or sensor-shape identification API.
nonisolated struct StartLogoViewport: Equatable {
    let windowSize: CGSize
    /// Turning the device half way round keeps the size and moves the safe
    /// area, and with it the place where the sheet rests.
    let safeArea: UIEdgeInsets
    /// The top safe area when it is deep enough to hold a camera, as on an
    /// upright iPhone with a notch or a Dynamic Island.
    let cameraSafeAreaTop: CGFloat?

    init(windowSize: CGSize, safeArea: UIEdgeInsets, isPhone: Bool) {
        self.windowSize = windowSize
        self.safeArea = safeArea
        let safeAreaTop = safeArea.top
        cameraSafeAreaTop =
            isPhone
            && windowSize.width.isFinite && windowSize.width > 0
            && windowSize.height.isFinite && windowSize.height > windowSize.width
            && safeAreaTop.isFinite && safeAreaTop >= 40
            && safeAreaTop < windowSize.height
            ? safeAreaTop
            : nil
    }
}
