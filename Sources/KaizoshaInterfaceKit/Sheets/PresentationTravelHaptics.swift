import UIKit
#if DEBUG
import OSLog
#endif

@MainActor final class PresentationTravelHaptics {
    enum Surface: String { case home, sheet, player }
    struct Attachment: Equatable { fileprivate let id = UUID() }
    struct ContactID: Equatable { private let id = UUID() }
    struct Sample {
        let point: CGPoint
        let timestamp: TimeInterval
    }
    enum Return {
        case observedSurface(Sample)
        case nativeSettlement(ObjectIdentifier)
        case none
    }
    enum Evidence {
        case admitted(ContactID, Sample)
        case moved(ContactID, Sample, suppressTexture: Bool = false)
        case released(ContactID, Return)
        case surface(Sample, settled: Bool)
        case settled(ObjectIdentifier, cancelled: Bool)
    }
    struct Emission {
        enum Kind { case texture, cancelledSettlement }
        let kind: Kind
        let intensity: CGFloat
        let location: CGPoint
    }

    private struct Path {
        let id: ContactID
        var latest: Sample
        var location: CGPoint
        var translation = CGSize.zero
        var tracker = KaizoshaLogoHapticTextureTracker()
    }
    private enum State {
        case idle
        case contact(Path)
        case observedReturn(Path)
        case awaitingNative(ObjectIdentifier, CGPoint)
    }
    private var state = State.idle
    private var attachment: Attachment?
    private weak var window: UIWindow?
    private weak var presentation: UIViewController?
    private let surface: Surface
    private let emissionReceiver: ((Emission, UIWindow) -> Void)?

    init(surface: Surface, emit: ((Emission, UIWindow) -> Void)? = nil) {
        self.surface = surface
        emissionReceiver = emit
    }

    deinit {}

    func attach(to window: UIWindow, presentation: UIViewController) -> Attachment {
        if self.window === window, self.presentation === presentation, let attachment { return attachment }
        invalidate()
        self.window = window
        self.presentation = presentation
        let attachment = Attachment()
        self.attachment = attachment
        return attachment
    }

    func receive(_ evidence: Evidence, attachment: Attachment) {
        guard self.attachment == attachment else { return }
        guard let window,
              presentation?.viewIfLoaded?.window === window,
              window.windowScene?.activationState == .foregroundActive else { invalidate(); return }
        switch evidence {
        case .admitted(let id, let sample):
            if emissionReceiver == nil { TextureHaptics.shared.prepare() }
            state = .contact(Path(id: id, latest: sample, location: sample.point))
            trace("admitted", location: sample.point)
        case .moved(let id, let sample, let suppress):
            guard case .contact(var path) = state, path.id == id else { return }
            advance(&path, to: sample, followsContact: true, suppress: suppress)
            state = .contact(path)
        case .released(let id, let outcome):
            guard case .contact(var path) = state, path.id == id else { return }
            switch outcome {
            case .observedSurface(let sample):
                path.latest = sample
                state = .observedReturn(path)
            case .nativeSettlement(let transition): state = .awaitingNative(transition, path.location)
            case .none: state = .idle
            }
            trace("released", location: path.location)
        case .surface(let sample, let settled):
            guard case .observedReturn(var path) = state else { return }
            advance(&path, to: sample, followsContact: false, suppress: false)
            state = settled ? .idle : .observedReturn(path)
        case .settled(let transition, let cancelled):
            guard case .awaitingNative(let expected, let location) = state, transition == expected else { return }
            state = .idle
            trace(cancelled ? "settled-cancelled" : "settled-committed", location: location)
            if cancelled { emit(.init(kind: .cancelledSettlement, intensity: 0.2, location: location)) }
        }
    }

    func invalidate() {
        if emissionReceiver == nil, attachment != nil { TextureHaptics.shared.settle() }
        state = .idle
        attachment = nil
        window = nil
        presentation = nil
    }

    private func advance(_ path: inout Path, to sample: Sample, followsContact: Bool, suppress: Bool) {
        guard sample.point.x.isFinite, sample.point.y.isFinite,
              sample.timestamp > path.latest.timestamp else { return }
        let delta = CGSize(width: sample.point.x - path.latest.point.x, height: sample.point.y - path.latest.point.y)
        let duration = CGFloat(sample.timestamp - path.latest.timestamp)
        path.latest = sample
        guard delta != .zero else { return }
        path.translation.width += delta.width
        path.translation.height += delta.height
        if followsContact { path.location = sample.point }
        let velocity = CGSize(width: delta.width / duration, height: delta.height / duration)
        // The hum follows every movement; the texture's spaced emissions
        // still mark the distance travelled for tests and the trace.
        if emissionReceiver == nil, !suppress {
            TextureHaptics.shared.glide(intensity: KaizoshaLogoDragPolicy.glideIntensity(
                translation: path.translation, velocity: velocity))
        }
        let feedback = path.tracker.feedback(translation: path.translation, velocity: velocity)
        if let feedback, !suppress {
            emit(.init(kind: .texture, intensity: feedback.intensity, location: path.location))
        }
    }

    private func emit(_ emission: Emission) {
        guard let window else { return }
        if let emissionReceiver {
            emissionReceiver(emission, window)
        } else if emission.kind == .cancelledSettlement {
            TextureHaptics.shared.tap(intensity: emission.intensity + 0.15)
        }
        trace(String(describing: emission.kind), location: emission.location, intensity: emission.intensity)
    }

    private func trace(_ event: String, location: CGPoint, intensity: CGFloat = 0) {
        #if DEBUG
        if ProcessInfo.processInfo.environment["KAIZOSHA_PRESENTATION_TRAVEL_TRACE"] == "1" {
            let message = "surface=\(surface.rawValue) event=\(event) t=\(ProcessInfo.processInfo.systemUptime) intensity=\(intensity) x=\(location.x) y=\(location.y)"
            Logger(subsystem: "org.kaizosha.InterfaceKit", category: "PresentationTravel").debug("\(message, privacy: .public)")
        }
        #endif
    }
}
