import SwiftUI
import AVFoundation
import Vision
import QuartzCore
import os

/// The orchestrator. Wires CameraEngine -> FaceMatcher -> PolicyEngine -> Locker,
/// owns enrollment, and publishes everything the menu-bar UI displays.
final class AppState: ObservableObject {
    enum Mode: Equatable { case idle, monitoring, enrolling }

    @Published private(set) var mode: Mode = .idle
    @Published var isPaused = false
    @Published var cameraAuthorized = (CameraEngine.authorizationStatus == .authorized)
    @Published var statusText = "Starting…"
    @Published var iconName = "eye"
    @Published var lastFaceCount = 0
    @Published var lastMinDistance: Float?
    @Published private(set) var isEnrolled = false
    @Published var enrollCaptured = 0

    let enrollTarget = 12
    let settings: AppSettings

    private let logger = Logger(subsystem: "com.ishaanpandey.facelock", category: "appstate")
    /// FACELOCK_DIAG=1 (env) or `defaults write … diagnosticMode -bool true` logs
    /// every frame's distance/threshold to /tmp/facelock-diag.log and SUPPRESSES locking.
    private let diagnostic = ProcessInfo.processInfo.environment["FACELOCK_DIAG"] == "1"
        || UserDefaults.standard.bool(forKey: "diagnosticMode")
    private let profile = FaceProfile()
    private let camera = CameraEngine()
    private let policy = PolicyEngine()
    private let matcher: FaceMatcher
    private var enrollPrints: [VNFeaturePrintObservation] = []

    // Mode is read on the camera's background queue; guard the snapshot.
    private let stateLock = NSLock()
    private var bgModeValue: Mode = .idle

    var session: AVCaptureSession { camera.session }

    init(settings: AppSettings) {
        self.settings = settings
        self.matcher = FaceMatcher(profile: profile, threshold: settings.matchThreshold)
        self.isEnrolled = profile.isEnrolled
        self.policy.update(config: settings.policyConfig)
        self.camera.onFrame = { [weak self] buffer in self?.handleFrame(buffer) }
        if diagnostic {
            DiagLog.reset()
            DiagLog.write("=== FaceLock diagnostic — locking SUPPRESSED — enrolled=\(profile.isEnrolled) samples=\(profile.sampleCount) ===")
        }
    }

    // MARK: lifecycle

    func bootstrap() {
        cameraAuthorized = (CameraEngine.authorizationStatus == .authorized)
        if cameraAuthorized {
            beginMonitoringOrPromptEnroll()
        } else {
            setStatus("Camera access needed", "exclamationmark.triangle")
        }
    }

    func requestCameraAccess() {
        Task {
            let granted = await CameraEngine.requestAccess()
            await MainActor.run {
                self.cameraAuthorized = granted
                if granted { self.beginMonitoringOrPromptEnroll() }
                else { self.setStatus("Camera access denied", "exclamationmark.triangle") }
            }
        }
    }

    private func beginMonitoringOrPromptEnroll() {
        if profile.isEnrolled {
            startMonitoring()
        } else {
            setStatus("Enroll your face to start", "person.crop.circle.badge.questionmark")
        }
    }

    func startMonitoring() {
        guard cameraAuthorized else { return }
        isPaused = false
        matcher.updateThreshold(settings.matchThreshold)
        policy.update(config: settings.policyConfig)
        setMode(.monitoring)
        camera.start()
        setStatus("Monitoring", "eye")
    }

    func pause() {
        isPaused = true
        camera.stop()
        setMode(.idle)
        setStatus("Paused", "pause.circle")
    }

    func resume() { startMonitoring() }

    func applySettingsChange() {
        matcher.updateThreshold(settings.matchThreshold)
        policy.update(config: settings.policyConfig)
    }

    // MARK: enrollment

    func startEnrollment() {
        guard cameraAuthorized else { requestCameraAccess(); return }
        enrollPrints.removeAll()
        enrollCaptured = 0
        setMode(.enrolling)
        camera.start()
        setStatus("Enrolling…", "person.crop.circle.badge.plus")
    }

    func cancelEnrollment() {
        enrollPrints.removeAll()
        enrollCaptured = 0
        setMode(.idle)
        if profile.isEnrolled {
            startMonitoring()
        } else {
            camera.stop()
            beginMonitoringOrPromptEnroll()
        }
    }

    private func finishEnrollment() {
        profile.replaceAll(with: enrollPrints)
        settings.baselineThreshold = Double(Calibration.baseline(for: enrollPrints))
        isEnrolled = true
        enrollPrints.removeAll()
        applySettingsChange()
        startMonitoring()
        logger.info("enrollment complete, baseline=\(self.settings.baselineThreshold)")
    }

    // MARK: frame handling (runs on the camera background queue)

    private func handleFrame(_ buffer: CVPixelBuffer) {
        switch currentBGMode() {
        case .monitoring:
            let outcome = matcher.process(buffer)
            DispatchQueue.main.async { self.consumeMonitor(outcome) }
        case .enrolling:
            if let fp = matcher.featurePrintOfLargestFace(buffer) {
                DispatchQueue.main.async { self.consumeEnroll(fp) }
            }
        case .idle:
            break
        }
    }

    private func consumeMonitor(_ outcome: MatchOutcome) {
        lastFaceCount = outcome.frame.faceCount
        lastMinDistance = outcome.minOwnerDistance

        let out = policy.evaluate(outcome.frame, at: CACurrentMediaTime())
        if diagnostic {
            let dist = outcome.minOwnerDistance.map { String(format: "%.3f", $0) } ?? "nil"
            DiagLog.write(String(format: "faces=%d owner=%@ unknown=%d minDist=%@ thr=%.3f shouldLock=%@",
                                 outcome.frame.faceCount,
                                 outcome.frame.ownerPresent ? "YES" : "no",
                                 outcome.frame.unknownCount, dist,
                                 settings.matchThreshold,
                                 out.shouldLock ? "LOCK" : "-"))
        }
        switch out.status {
        case .clear:
            setStatus(outcome.frame.ownerPresent ? "You're here" : "Monitoring", "eye")
        case .arming(_, let held, let threshold):
            let remaining = max(0, threshold - held)
            setStatus(String(format: "Locking in %.0fs…", ceil(remaining)), "exclamationmark.shield")
        }
        if out.shouldLock {
            if diagnostic {
                logger.notice("DIAG would lock — suppressed in diagnostic mode")
            } else {
                logger.warning("lock condition met -> locking screen")
                Locker.lock()
                setStatus("Locked", "lock.fill")
            }
        }
    }

    private func consumeEnroll(_ fp: VNFeaturePrintObservation) {
        guard mode == .enrolling else { return }
        enrollPrints.append(fp)
        enrollCaptured = enrollPrints.count
        if enrollCaptured >= enrollTarget { finishEnrollment() }
    }

    // MARK: helpers

    private func setMode(_ m: Mode) {
        mode = m
        stateLock.lock(); bgModeValue = m; stateLock.unlock()
    }

    private func currentBGMode() -> Mode {
        stateLock.lock(); defer { stateLock.unlock() }
        return bgModeValue
    }

    private func setStatus(_ text: String, _ icon: String) {
        statusText = text
        iconName = icon
    }
}
