import CoreGraphics
import Foundation

/// The resolved presentation values for the Kaizōsha launch mark.
nonisolated struct KaizoshaLaunchLogoPresentation: Equatable {
    let center: CGPoint
    let scaleX: CGFloat
    let scaleY: CGFloat
    let opacity: Double
    let blurRadius: CGFloat
    let tiltDegrees: Double
    let dragProgress: CGFloat
    let normalizedVelocity: CGFloat
}

/// Where the mark goes as the Start sheet is pulled away.
nonisolated enum KaizoshaLaunchLogoDestination: Equatable {
    /// Into the camera or Dynamic Island showing at this frame in the window.
    case sensor(CGRect)
    /// No camera is showing, as on an iPad or an unfolded iPhone: the mark fades where it stands.
    case fade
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
/// visual handoff toward the camera or Dynamic Island.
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
        restingCenter: CGPoint,
        destination: KaizoshaLaunchLogoDestination,
        sheetVelocity: CGFloat,
        reduceMotion: Bool
    ) -> KaizoshaLaunchLogoPresentation {
        let progress = dragProgress(
            sheetTop: sheetTop,
            restingSheetTop: restingSheetTop,
            windowHeight: windowHeight
        )
        let normalizedVelocity = min(max(sheetVelocity / 1_500, -1), 1)

        guard !reduceMotion else {
            return KaizoshaLaunchLogoPresentation(
                center: restingCenter,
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
        guard case .sensor(let sensor) = destination else {
            let scale = interpolate(1, 0.86, movementProgress)
            return KaizoshaLaunchLogoPresentation(
                center: restingCenter,
                scaleX: scale,
                scaleY: scale,
                opacity: 1 - Double(movementProgress),
                blurRadius: 0,
                tiltDegrees: 0,
                // Nothing pulls on the mark, so its material stays still.
                dragProgress: 0,
                normalizedVelocity: 0
            )
        }
        // The mark flattens along the camera's longer side: across for a phone
        // held upright, down for one held in landscape.
        let length = max(sensor.width, sensor.height)
        let endLength = min(0.56, length * 0.72 / KaizoshaLogoArtworkLayout.artworkWidth)
        let standsUpright = sensor.height > sensor.width * 1.3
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
        let along = interpolate(1, endLength, horizontalCollapse)
        let across = max(
            interpolate(1, 0.045, verticalCollapse) + stretchEnvelope * 0.16,
            0.045
        )
        return KaizoshaLaunchLogoPresentation(
            center: CGPoint(
                x: interpolate(restingCenter.x, sensor.midX, movementProgress),
                y: interpolate(restingCenter.y, sensor.midY, movementProgress)
            ),
            scaleX: standsUpright ? across : along,
            scaleY: standsUpright ? along : across,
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

    /// Optically centered in everything above the sheet, measured from the top
    /// of the screen rather than from the safe area.
    static func restingCenter(aboveSheetAt restingSheetTop: CGFloat, windowWidth: CGFloat) -> CGPoint {
        CGPoint(
            x: windowWidth / 2,
            y: max(restingSheetTop, 1) * 0.5 + KaizoshaLogoArtworkLayout.opticalCenterOffsetY
        )
    }

    /// The camera or Dynamic Island among the regions the system keeps clear.
    ///
    /// A folding iPhone reports its camera, and the larger room the camera can
    /// grow into. Other iPhones report a band along the whole edge, as deep as
    /// the island reaches, so the island is in the middle of its inner side.
    static func sensor(among regions: [CGRect], in size: CGSize) -> CGRect? {
        guard let region = regions.min(by: { $0.width * $0.height < $1.width * $1.height }) else { return nil }
        let length: CGFloat = 125, depth: CGFloat = 37
        if region.width >= size.width * 0.9 {
            let height = min(depth, region.height)
            let y = region.midY < size.height / 2 ? region.maxY - height : region.minY
            return CGRect(x: region.midX - length / 2, y: y, width: length, height: height)
        }
        if region.height >= size.height * 0.9 {
            let width = min(depth, region.width)
            let x = region.midX < size.width / 2 ? region.maxX - width : region.minX
            return CGRect(x: x, y: region.midY - length / 2, width: width, height: length)
        }
        return region
    }

    /// Where the camera is taken to be on systems that cannot say: at the top
    /// center, as far down as the safe area suggests.
    static func assumedSensor(safeAreaTop: CGFloat, windowWidth: CGFloat) -> CGRect {
        let size = CGSize(width: 125, height: 36)
        let centerY = min(max(safeAreaTop * 0.42, 18), 32)
        return CGRect(x: (windowWidth - size.width) / 2, y: centerY - size.height / 2, width: size.width, height: size.height)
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
