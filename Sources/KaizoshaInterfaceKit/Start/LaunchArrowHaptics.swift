import CoreHaptics
import UIKit

/// How visible the app is while the launch arrows play.
nonisolated enum LaunchActivity: Sendable {
    case active, inactive, background
}

nonisolated enum LaunchArrowHapticPattern {
    private static let envelope: [(time: Double, intensity: Float)] = [
        (0, 0.06), (0.3, 0.18), (0.7, 0.36), (0.94, 0.48), (0.98, 0)
    ]

    static func make(duration: TimeInterval, elapsed: TimeInterval) throws -> CHHapticPattern? {
        guard duration.isFinite, elapsed.isFinite,
              elapsed >= 0, elapsed < duration * 0.8 else { return nil }
        let position = elapsed / duration
        guard let segment = envelope.indices.dropFirst().first(where: {
            envelope[$0].time > position
        }) else { return nil }
        let lower = envelope[segment - 1]
        let upper = envelope[segment]
        let fraction = Float((position - lower.time) / (upper.time - lower.time))
        let intensity = lower.intensity + (upper.intensity - lower.intensity) * fraction
        let points = [CHHapticParameterCurve.ControlPoint(relativeTime: 0, value: intensity)]
            + envelope.dropFirst(segment).map {
                CHHapticParameterCurve.ControlPoint(
                    relativeTime: $0.time * duration - elapsed, value: $0.intensity
                )
            }
        let event = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.15),
                CHHapticEventParameter(parameterID: .attackTime, value: 0.025)
            ],
            relativeTime: 0,
            duration: duration * 0.98 - elapsed
        )
        let curve = CHHapticParameterCurve(
            parameterID: .hapticIntensityControl, controlPoints: points, relativeTime: 0
        )
        return try CHHapticPattern(events: [event], parameterCurves: [curve])
    }
}

@MainActor
final class LaunchArrowHaptics {
    private enum State {
        case pending(Timeline)
        case started(Session)
        case ended
    }

    private struct Timeline {
        let startedAt: ContinuousClock.Instant
        let duration: TimeInterval

        var elapsed: TimeInterval {
            let components = startedAt.duration(to: .now).components
            return Double(components.seconds) + Double(components.attoseconds) / 1e18
        }
    }

    private var state = State.ended

    func begin(startedAt: ContinuousClock.Instant, duration: TimeInterval, activity: LaunchActivity) {
        cancel()
        guard InterfaceHaptics.isEnabled(.launch) else { return }
        state = .pending(Timeline(startedAt: startedAt, duration: duration))
        activityChanged(to: activity)
    }

    func activityChanged(to activity: LaunchActivity) {
        switch activity {
        case .active:
            startPending()
        case .inactive:
            if case .started = state { cancel() }
        case .background:
            cancel()
        }
    }

    private func startPending() {
        guard case .pending(let timeline) = state,
              UIApplication.shared.applicationState == .active else { return }
        state = .ended
        guard timeline.elapsed < timeline.duration * 0.8,
              CHHapticEngine.capabilitiesForHardware().supportsHaptics,
              let engine = try? CHHapticEngine() else { return }
        let session = Session(engine: engine, timeline: timeline)
        state = .started(session)
        session.start()
    }

    func cancel() {
        let previous = state
        state = .ended
        if case .started(let session) = previous { session.end() }
    }

    @MainActor
    private final class Session {
        private enum State {
            case starting
            case playing(any CHHapticPatternPlayer)
            case ended
        }

        private let engine: CHHapticEngine
        private let timeline: Timeline
        private var state = State.starting

        init(engine: CHHapticEngine, timeline: Timeline) {
            self.engine = engine
            self.timeline = timeline
            engine.playsHapticsOnly = true
            engine.isMutedForAudio = true
            engine.isAutoShutdownEnabled = true
        }

        func start() {
            engine.resetHandler = { [weak self] in
                Task { @MainActor in self?.end() }
            }
            engine.stoppedHandler = { [weak self] _ in
                Task { @MainActor in self?.end() }
            }
            engine.start { [self] error in
                let succeeded = error == nil
                Task { @MainActor in engineStarted(succeeded: succeeded) }
            }
        }

        private func engineStarted(succeeded: Bool) {
            guard case .starting = state else {
                engine.stop(completionHandler: nil)
                return
            }
            guard succeeded, UIApplication.shared.applicationState == .active else {
                end()
                return
            }
            do {
                guard let pattern = try LaunchArrowHapticPattern.make(
                    duration: timeline.duration, elapsed: timeline.elapsed
                ) else {
                    end()
                    return
                }
                let player = try engine.makePlayer(with: pattern)
                state = .playing(player)
                guard timeline.elapsed < timeline.duration * 0.8,
                      UIApplication.shared.applicationState == .active else {
                    end()
                    return
                }
                try player.start(atTime: CHHapticTimeImmediate)
                engine.notifyWhenPlayersFinished { @Sendable [weak self] _ in
                    Task { @MainActor in self?.end() }
                    return .stopEngine
                }
            } catch {
                end()
            }
        }

        func end() {
            if case .ended = state { return }
            let previous = state
            state = .ended
            if case .playing(let player) = previous { try? player.cancel() }
            engine.resetHandler = {}
            engine.stoppedHandler = { _ in }
            engine.stop(completionHandler: nil)
        }
    }
}
