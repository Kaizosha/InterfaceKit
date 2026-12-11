import CoreGraphics

/// Native window geometry for one Start presentation. The inset threshold is a
/// layout heuristic, not a hardware or sensor-shape identification API.
nonisolated struct StartLogoViewport: Equatable {
    let windowSize: CGSize
    let islandStyleSafeAreaTop: CGFloat?

    init(windowSize: CGSize, safeAreaTop: CGFloat, isPhone: Bool) {
        self.windowSize = windowSize
        islandStyleSafeAreaTop =
            isPhone
            && windowSize.width.isFinite && windowSize.width > 0
            && windowSize.height.isFinite && windowSize.height > windowSize.width
            && safeAreaTop.isFinite && safeAreaTop >= 55
            && safeAreaTop < windowSize.height
            ? safeAreaTop
            : nil
    }

    func resolvedSafeAreaTop(fallback: CGFloat) -> CGFloat {
        islandStyleSafeAreaTop ?? fallback
    }
}
