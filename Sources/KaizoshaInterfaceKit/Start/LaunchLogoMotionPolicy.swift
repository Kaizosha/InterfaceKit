import CoreGraphics
import Foundation

/// The resolved presentation values for the Kaizōsha launch mark.
nonisolated struct KaizoshaLaunchLogoPresentation: Equatable {
    let centerY: CGFloat
    let scaleX: CGFloat
    let scaleY: CGFloat
    let opacity: Double
    let blurRadius: CGFloat
    let tiltDegrees: Double
    let dragProgress: CGFloat
    let normalizedVelocity: CGFloat
}

/// One frame of the short continuation used after the native sheet leaves from the view hierarchy.
nonisolated struct KaizoshaLaunchLogoHandoffSample: Equatable {
    let sheetTop: CGFloat
    let sheetVelocity: CGFloat
    let progress: CGFloat
}

/// Preserves the native sheet's sampled position and release velocity while
/// finishing the last few frames of the visual handoff. A cubic Hermite curve
/// gives the continuation the same initial velocity and a zero-velocity landing.
nonisolated struct KaizoshaLaunchLogoHandoffTrajectory: Equatable {
    let startSheetTop: CGFloat
    let targetSheetTop: CGFloat
    let releaseVelocity: CGFloat
    let duration: CFTimeInterval

    private let initialTangent: CGFloat

    init?(
        sheetTop: CGFloat,
        restingSheetTop: CGFloat,
        windowHeight: CGFloat,
        releaseVelocity: CGFloat
    ) {
        let targetSheetTop =
            restingSheetTop
            + KaizoshaLaunchLogoMotionPolicy.responsiveTravel(
                restingSheetTop: restingSheetTop,
                windowHeight: windowHeight
            )
        let startSheetTop = min(
            max(sheetTop, restingSheetTop),
            targetSheetTop
        )
        let remainingTravel = targetSheetTop - startSheetTop
        guard remainingTravel > 0.5 else {
            return nil
        }

        let launchVelocity = min(max(releaseVelocity, 420), 2_200)
        let duration = min(
            max(
                CFTimeInterval(remainingTravel * 1.65 / launchVelocity),
                0.12
            ),
            0.34
        )

        self.startSheetTop = startSheetTop
        self.targetSheetTop = targetSheetTop
        self.releaseVelocity = launchVelocity
        self.duration = duration
        initialTangent = min(
            launchVelocity * CGFloat(duration),
            remainingTravel * 1.65
        )
    }

    func sample(at elapsed: CFTimeInterval) -> KaizoshaLaunchLogoHandoffSample {
        let progress = CGFloat(min(max(elapsed / duration, 0), 1))
        let progressSquared = progress * progress
        let progressCubed = progressSquared * progress
        let startBasis = 2 * progressCubed - 3 * progressSquared + 1
        let tangentBasis = progressCubed - 2 * progressSquared + progress
        let endBasis = -2 * progressCubed + 3 * progressSquared
        let sheetTop = min(
            max(
                startBasis * startSheetTop
                    + tangentBasis * initialTangent
                    + endBasis * targetSheetTop,
                startSheetTop
            ),
            targetSheetTop
        )

        let startDerivative = 6 * progressSquared - 6 * progress
        let tangentDerivative = 3 * progressSquared - 4 * progress + 1
        let endDerivative = -6 * progressSquared + 6 * progress
        let sheetVelocity = max(
            (startDerivative * startSheetTop
                + tangentDerivative * initialTangent
                + endDerivative * targetSheetTop) / CGFloat(duration),
            0
        )

        return KaizoshaLaunchLogoHandoffSample(
            sheetTop: sheetTop,
            sheetVelocity: sheetVelocity,
            progress: progress
        )
    }
}

/// Converts native Start-sheet movement into a bounded, device-independent
/// visual handoff toward the top sensor housing.
nonisolated enum KaizoshaLaunchLogoMotionPolicy {
    static let maximumSheetTiltDegrees: Double = 3.5
    static let sheetPerspective: CGFloat = 0.35
    static let interactionPerspective: CGFloat = 0.32

    static func responsiveTravel(
        restingSheetTop: CGFloat,
        windowHeight: CGFloat
    ) -> CGFloat {
        let availableTravel = max(windowHeight - restingSheetTop, 1)
        return min(max(availableTravel * 0.42, 140), 260)
    }

    static func dragProgress(
        sheetTop: CGFloat,
        restingSheetTop: CGFloat,
        windowHeight: CGFloat
    ) -> CGFloat {
        let responsiveTravel = responsiveTravel(
            restingSheetTop: restingSheetTop,
            windowHeight: windowHeight
        )
        return min(max((sheetTop - restingSheetTop) / responsiveTravel, 0), 1)
    }

    static func presentation(
        sheetTop: CGFloat,
        restingSheetTop: CGFloat,
        windowHeight: CGFloat,
        safeAreaTop: CGFloat,
        sheetVelocity: CGFloat,
        reduceMotion: Bool
    ) -> KaizoshaLaunchLogoPresentation {
        let progress = dragProgress(
            sheetTop: sheetTop,
            restingSheetTop: restingSheetTop,
            windowHeight: windowHeight
        )
        // Optically centered in everything above the sheet, measured from the
        // top of the screen rather than from the safe area.
        let restingCenterY = max(restingSheetTop, 1) * 0.5
            + KaizoshaLogoArtworkLayout.opticalCenterOffsetY
        let sensorCenterY = min(max(safeAreaTop * 0.42, 18), 32)
        let normalizedVelocity = min(max(sheetVelocity / 1_500, -1), 1)

        guard !reduceMotion else {
            return KaizoshaLaunchLogoPresentation(
                centerY: restingCenterY,
                scaleX: 1,
                scaleY: 1,
                opacity: 1 - Double(progress),
                blurRadius: 0,
                tiltDegrees: 0,
                dragProgress: progress,
                normalizedVelocity: 0
            )
        }

        let movementProgress = smoothstep(
            edge0: 0,
            edge1: 1,
            value: progress
        )
        let horizontalCollapse = smoothstep(
            edge0: 0.08,
            edge1: 1,
            value: progress
        )
        let verticalCollapse = smoothstep(
            edge0: 0.22,
            edge1: 1,
            value: progress
        )
        let stretchEnvelope =
            CGFloat(
                sin(Double(progress) * .pi)
            ) * (1 - verticalCollapse * 0.45)
        let completionFade = smoothstep(
            edge0: 0.9,
            edge1: 1,
            value: progress
        )
        return KaizoshaLaunchLogoPresentation(
            centerY: interpolate(
                restingCenterY,
                sensorCenterY,
                movementProgress
            ),
            scaleX: interpolate(1, 0.56, horizontalCollapse),
            scaleY: max(
                interpolate(1, 0.045, verticalCollapse)
                    + stretchEnvelope * 0.16,
                0.045
            ),
            opacity: 1 - Double(completionFade),
            blurRadius: completionFade * 0.8,
            tiltDegrees: Double(
                normalizedVelocity * (1 - movementProgress)
                    * -CGFloat(maximumSheetTiltDegrees)
            ),
            dragProgress: progress,
            normalizedVelocity: normalizedVelocity
        )
    }

    private static func interpolate(
        _ start: CGFloat,
        _ end: CGFloat,
        _ progress: CGFloat
    ) -> CGFloat {
        start + (end - start) * progress
    }

    private static func smoothstep(
        edge0: CGFloat,
        edge1: CGFloat,
        value: CGFloat
    ) -> CGFloat {
        let progress = min(max((value - edge0) / (edge1 - edge0), 0), 1)
        return progress * progress * (3 - 2 * progress)
    }
}
