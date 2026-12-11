import UIKit

@MainActor final class PresentationTravelObserver: NSObject {
    private enum Admission { case waiting(CGPoint), admitted }
    private struct Contact {
        let id = PresentationTravelHaptics.ContactID()
        var latest: PresentationTravelHaptics.Sample
        var admission: Admission
    }
    let samplingView = SheetMotionSamplingView()
    private let surface: PresentationTravelHaptics.Surface
    private let haptics: PresentationTravelHaptics
    private weak var window: UIWindow?
    private var attachment: PresentationTravelHaptics.Attachment?
    private var contact: Contact?
    private var nativeInteraction: ObjectIdentifier?
    private var layout: (window: CGSize, width: CGFloat)?
    private var frame = CGRect.zero
    private var sampleTime: TimeInterval = 0
    private var stationarySamples = 0
    private var isCovered = false
    var isEnabled = true {
        didSet {
            if !isEnabled { samplingView.isSamplingEnabled = false }
            updateObservation()
        }
    }
    private lazy var observer = PresentationContactObserver(
        shouldObserve: { [weak self] point, hit in self?.shouldObserve(point, hit: hit) == true },
        onBegin: { [weak self] point, time, _ in self?.begin(at: point, timestamp: time) },
        onMove: { [weak self] point, time in self?.move(to: point, timestamp: time) },
        onEnd: { [weak self] cancelled in self?.end(cancelled: cancelled) }
    )

    init(surface: PresentationTravelHaptics.Surface,
         haptics: PresentationTravelHaptics? = nil) {
        self.surface = surface
        self.haptics = haptics ?? PresentationTravelHaptics(surface: surface)
        super.init()
        samplingView.isSamplingEnabled = false
        samplingView.onWindowChanged = { [weak self] window in self?.changeWindow(window) }
        samplingView.onSample = { [weak self] frame, model, window, time in
            self?.sample(frame: frame, model: model, window: window, timestamp: time)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(sceneChanged(_:)),
            name: UIScene.willDeactivateNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(sceneChanged(_:)),
            name: UIScene.didActivateNotification, object: nil)
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    func stop() {
        changeWindow(nil)
        samplingView.stopSampling()
        samplingView.removeFromSuperview()
    }

    func admitNativeInteraction(_ id: ObjectIdentifier) {
        guard surface == .player, updateObservation() else { return }
        nativeInteraction = id
        admitContact()
    }

    func releaseNativeInteraction(_ id: ObjectIdentifier) {
        guard nativeInteraction == id else { return }
        if let contact, case .admitted = contact.admission {
            send(.released(contact.id, .nativeSettlement(id)))
        }
        contact = nil
    }

    func settleNativeInteraction(_ id: ObjectIdentifier, cancelled: Bool) {
        samplingView.sample(at: ProcessInfo.processInfo.systemUptime)
        guard nativeInteraction == id, updateObservation() else { return }
        releaseNativeInteraction(id)
        send(.settled(id, cancelled: cancelled))
        nativeInteraction = nil
    }

    func invalidate() {
        samplingView.isSamplingEnabled = false
        haptics.invalidate()
        attachment = nil
        contact = nil
        nativeInteraction = nil
        stationarySamples = 0
    }

    func setCovered(_ covered: Bool) {
        isCovered = covered
        updateObservation()
    }

    private var host: UIViewController? {
        var responder: UIResponder? = samplingView
        while let current = responder {
            if var controller = current as? UIViewController {
                while let parent = controller.parent { controller = parent }
                return controller
            }
            responder = current.next
        }
        return nil
    }

    private func hasChild(_ controller: UIViewController) -> Bool {
        controller.presentedViewController != nil || controller.children.contains(where: hasChild)
    }

    @discardableResult private func updateObservation() -> Bool {
        guard isEnabled, !isCovered, let window, let host, host.viewIfLoaded?.window === window,
              window.windowScene?.activationState == .foregroundActive else {
            observer.isEnabled = false
            observer.view?.removeGestureRecognizer(observer)
            invalidate()
            return false
        }
        if observer.view !== window { window.addGestureRecognizer(observer) }
        observer.isEnabled = true
        guard !hasChild(host) else { invalidate(); return false }
        attachment = haptics.attach(to: window, presentation: host)
        return true
    }

    private func shouldObserve(_ point: CGPoint, hit: UIView?) -> Bool {
        guard updateObservation(), let host, let hit, let window,
              !host.isBeingPresented, hit.isDescendant(of: host.view),
              host.view.convert(host.view.bounds, to: window).contains(point) else { return false }
        return !host.isBeingDismissed || host.transitionCoordinator?.isInteractive == true
    }

    func begin(at point: CGPoint, timestamp: TimeInterval) {
        guard updateObservation() else { return }
        samplingView.sample(at: timestamp)
        contact = Contact(latest: .init(point: point, timestamp: timestamp), admission: .waiting(frame.origin))
        samplingView.isSamplingEnabled = surface == .sheet
        if surface == .player, nativeInteraction != nil, host?.transitionCoordinator?.isInteractive == true {
            admitContact()
        }
    }

    func move(to point: CGPoint, timestamp: TimeInterval) {
        guard updateObservation(), var contact else { return }
        contact.latest = .init(point: point, timestamp: timestamp)
        self.contact = contact
        samplingView.sample(at: timestamp)
        if let contact = self.contact, case .admitted = contact.admission {
            send(.moved(contact.id, contact.latest))
        }
    }

    func end(cancelled: Bool) {
        guard let contact else { return }
        if cancelled {
            invalidate()
        } else if case .admitted = contact.admission {
            if surface == .player, let nativeInteraction {
                send(.released(contact.id, .nativeSettlement(nativeInteraction)))
            } else {
                send(.released(contact.id, .observedSurface(.init(point: frame.origin, timestamp: sampleTime))))
                stationarySamples = 0
            }
        }
        self.contact = nil
        if case .waiting = contact.admission { samplingView.isSamplingEnabled = false }
    }

    private func admitContact() {
        guard var contact, case .waiting = contact.admission else { return }
        contact.admission = .admitted
        self.contact = contact
        send(.admitted(contact.id, contact.latest))
    }

    func sample(frame: CGRect, model: CGRect, window: CGRect, timestamp: TimeInterval) {
        guard updateObservation() else { return }
        if let layout, layout.window != window.size || layout.width != model.width {
            invalidate()
            _ = updateObservation()
        }
        layout = (window.size, model.width)
        stationarySamples = hypot(frame.minX - self.frame.minX, frame.minY - self.frame.minY) < 0.1
            ? stationarySamples + 1 : 0
        self.frame = frame
        sampleTime = timestamp
        if surface == .sheet {
            if let contact, case .waiting(let origin) = contact.admission,
               hypot(frame.minX - origin.x, frame.minY - origin.y) > 1 { admitContact() }
            if host?.isBeingDismissed == true, let transition = host?.transitionCoordinator,
               !transition.isInteractive, !transition.isCancelled {
                invalidate()
                return
            }
            send(.surface(.init(point: frame.origin, timestamp: timestamp),
                settled: stationarySamples >= 5 && host?.transitionCoordinator == nil))
            if contact == nil, stationarySamples >= 5, host?.transitionCoordinator == nil {
                samplingView.isSamplingEnabled = false
            }
        }
    }

    private func send(_ evidence: PresentationTravelHaptics.Evidence) {
        if let attachment { haptics.receive(evidence, attachment: attachment) }
    }

    private func changeWindow(_ window: UIWindow?) {
        observer.isEnabled = false
        observer.view?.removeGestureRecognizer(observer)
        invalidate()
        layout = nil
        self.window = window
        updateObservation()
    }

    @objc private func sceneChanged(_ notification: Notification) {
        guard notification.object as? UIWindowScene === window?.windowScene else { return }
        if notification.name == UIScene.willDeactivateNotification {
            observer.isEnabled = false
            observer.view?.removeGestureRecognizer(observer)
            invalidate()
            samplingView.stopSampling()
        } else {
            updateObservation()
        }
    }
}
