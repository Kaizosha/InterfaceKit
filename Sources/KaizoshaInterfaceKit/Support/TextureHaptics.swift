import CoreHaptics
import UIKit

/// The feel under a drag, on a sheet, the mark or Credits: one smooth hum
/// that swells as the finger speeds up and fades as it slows or stops.
///
/// The hum is a single continuous player, raised and lowered as the finger
/// moves. Earlier versions played a separate tap every few points through a
/// UIKit feedback generator. Those taps felt like a row of clicks rather than
/// one movement, and each took a player from the app's shared haptic engine
/// that came back only after a few seconds of rest, so dragging up and down
/// for a while used them all and the feel went silent, even into the next drag.
@MainActor
final class TextureHaptics {
    static let shared = TextureHaptics()

    /// Below the middle, so the hum is round and soft rather than buzzy,
    /// yet firm enough to feel through the case.
    static let sharpness: Float = 0.3
    /// How long the hum holds after the last movement before it fades.
    static let holdAfterMovement: TimeInterval = 0.07
    /// How long the player stays ready after the hum fades, so the next
    /// movement starts at once.
    static let restAfterFade: TimeInterval = 0.8
    /// A continuous event lasts at most 30 seconds; the player starts again after.
    private static let humDuration: TimeInterval = 30

    private var engine: CHHapticEngine?
    private var player: CHHapticAdvancedPatternPlayer?
    private var isEngineRunning = false
    private var isEngineStarting = false
    private var isPlaying = false
    private var level: Float = 0
    private var generation = 0
    private let isSupported = CHHapticEngine.capabilitiesForHardware().supportsHaptics

    // See StartSheetMotionState's deinitializer for the iOS 26 runtime workaround.
    deinit {}

    /// Starts the engine as a finger lands, so the hum begins with the first movement.
    func prepare() {
        guard !isEngineRunning, !isEngineStarting, UIApplication.shared.applicationState == .active,
              let engine = resolvedEngine() else { return }
        isEngineStarting = true
        engine.start { [weak self] error in
            let started = error == nil
            Task { @MainActor in
                self?.isEngineStarting = false
                if started { self?.isEngineRunning = true }
            }
        }
    }

    /// Sets the hum for the latest movement. `intensity` runs from 0, still,
    /// to 1; the hum eases toward it so frame-to-frame jitter in the finger's
    /// speed is not felt, and fades by itself once movement stops.
    func glide(intensity: CGFloat) {
        guard UIApplication.shared.applicationState == .active,
              let engine = resolvedEngine() else { return }
        let target = Float(min(max(intensity, 0), 1))
        // A hum starting from rest begins at the finger's speed; after that it eases.
        level = isPlaying ? level + (target - level) * 0.45 : target
        do {
            if !isEngineRunning {
                try engine.start()
                isEngineRunning = true
            }
            let player = try resolvedPlayer(engine)
            if !isPlaying {
                try player.start(atTime: CHHapticTimeImmediate)
                isPlaying = true
            }
            try player.sendParameters(
                [CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: level, relativeTime: 0)],
                atTime: CHHapticTimeImmediate
            )
        } catch {
            // The engine stopped or reset under it; the next movement starts it again.
            discardPlayer()
            isEngineRunning = false
        }
        scheduleFade()
    }

    /// Fades the hum at once, as a drag ends.
    func settle() {
        generation &+= 1
        fade(generation)
    }

    /// One soft tap, as a pulled sheet springs back.
    func tap(intensity: CGFloat) {
        guard UIApplication.shared.applicationState == .active,
              let engine = resolvedEngine() else { return }
        do {
            if !isEngineRunning {
                try engine.start()
                isEngineRunning = true
            }
            let tap = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(min(max(intensity, 0), 1))),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3),
                ],
                relativeTime: 0
            )
            try engine.makePlayer(with: CHHapticPattern(events: [tap], parameters: [])).start(atTime: CHHapticTimeImmediate)
        } catch {
            isEngineRunning = false
        }
    }

    private func scheduleFade() {
        generation &+= 1
        let expected = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.holdAfterMovement) { [weak self] in
            MainActor.assumeIsolated { self?.fade(expected) }
        }
    }

    private func fade(_ expected: Int) {
        guard expected == generation else { return }
        level = 0
        if isPlaying, let player {
            try? player.sendParameters(
                [CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: 0, relativeTime: 0)],
                atTime: CHHapticTimeImmediate
            )
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.restAfterFade) { [weak self] in
            MainActor.assumeIsolated { self?.rest(expected) }
        }
    }

    private func rest(_ expected: Int) {
        guard expected == generation, isPlaying, let player else { return }
        try? player.stop(atTime: CHHapticTimeImmediate)
        isPlaying = false
    }

    private func resolvedPlayer(_ engine: CHHapticEngine) throws -> CHHapticAdvancedPatternPlayer {
        if let player { return player }
        let hum = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: Self.sharpness),
            ],
            relativeTime: 0,
            duration: Self.humDuration
        )
        let player = try engine.makeAdvancedPlayer(with: CHHapticPattern(events: [hum], parameters: []))
        player.completionHandler = { [weak self] _ in
            Task { @MainActor in self?.isPlaying = false }
        }
        self.player = player
        return player
    }

    private func discardPlayer() {
        if isPlaying { try? player?.stop(atTime: CHHapticTimeImmediate) }
        player = nil
        isPlaying = false
        level = 0
    }

    private func resolvedEngine() -> CHHapticEngine? {
        if let engine { return engine }
        guard isSupported, let engine = try? CHHapticEngine() else { return nil }
        engine.playsHapticsOnly = true
        engine.isMutedForAudio = true
        engine.isAutoShutdownEnabled = true
        // A reset or stop leaves the player unusable, so the next movement makes a new one.
        engine.resetHandler = { [weak self] in
            Task { @MainActor in self?.discardPlayer(); self?.isEngineRunning = false }
        }
        engine.stoppedHandler = { [weak self] _ in
            Task { @MainActor in self?.discardPlayer(); self?.isEngineRunning = false }
        }
        self.engine = engine
        return engine
    }
}
