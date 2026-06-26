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
    @Published var intruderCount = 0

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
    private let voter = FrameVoter()
    private let hud = HUDController()
    private var snoozeUntil: Double = 0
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
        self.matcher.livenessEnabled = settings.livenessEnabled
        self.intruderCount = IntruderLog.events().count
        self.hud.onCancel = { [weak self] in self?.snooze() }
        if diagnostic {
            DiagLog.reset()
            DiagLog.write("=== FaceLock diagnostic — locking SUPPRESSED — enrolled=\(profile.isEnrolled) samples=\(profile.sampleCount) ===")
        }
    }

    // MARK: lifecycle

    func bootstrap() {
        if settings.notificationsEnabled { Notifier.requestAuthorization() }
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
        matcher.livenessEnabled = settings.livenessEnabled
        policy.update(config: settings.policyConfig)
        voter.reset()
        hud.hide()
        setMode(.monitoring)
        camera.start()
        setStatus("Monitoring", "eye")
    }

    func pause() {
        isPaused = true
        camera.stop()
        hud.hide()
        setMode(.idle)
        setStatus("Paused", "pause.circle")
    }

    /// Cancel an imminent lock and suppress locking for a short cooldown.
    func snooze() {
        snoozeUntil = CACurrentMediaTime() + 10
        policy.reset()
        voter.reset()
        hud.hide()
        setStatus("Snoozed 10s", "zzz")
    }

    func resume() { startMonitoring() }

    func applySettingsChange() {
        matcher.updateThreshold(settings.matchThreshold)
        matcher.livenessEnabled = settings.livenessEnabled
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

        let now = CACurrentMediaTime()

        // Snooze cooldown: user cancelled an imminent lock.
        if now < snoozeUntil {
            policy.reset()
            hud.hide()
            setStatus("Snoozed", "zzz")
            return
        }

        // Temporal voting smooths noisy frames before the policy sees them.
        let voted = voter.vote(outcome.frame)
        let out = policy.evaluate(voted, at: now)

        if diagnostic {
            let dist = outcome.minOwnerDistance.map { String(format: "%.3f", $0) } ?? "nil"
            DiagLog.write(String(format: "faces=%d owner=%@ unknown=%d minDist=%@ thr=%.3f shouldLock=%@",
                                 voted.faceCount, voted.ownerPresent ? "YES" : "no",
                                 voted.unknownCount, dist, settings.matchThreshold,
                                 out.shouldLock ? "LOCK" : "-"))
        }

        switch out.status {
        case .clear:
            hud.hide()
            setStatus(voted.ownerPresent ? "You're here" : "Monitoring", "eye")
        case .arming(let rule, let held, let threshold):
            let remaining = max(0, threshold - held)
            hud.present(remaining: remaining, total: threshold, reason: reasonText(rule))
            setStatus(String(format: "Locking in %.0fs…", ceil(remaining)), "exclamationmark.shield")
        }

        if out.shouldLock {
            hud.hide()
            let reason = reasonText(out.lockedBy)
            if diagnostic {
                DiagLog.write("DIAG would lock — suppressed (\(reason))")
            } else {
                logger.warning("lock condition met -> locking screen (\(reason))")
                Locker.lock()
                if settings.notificationsEnabled { Notifier.lockFired(reason: reason) }
                if isStrangerLock(out.lockedBy), let jpeg = outcome.snapshotJPEG {
                    IntruderLog.record(jpeg: jpeg, reason: reason, date: Date())
                    intruderCount = IntruderLog.events().count
                }
                setStatus("Locked", "lock.fill")
            }
            voter.reset()
        }
    }

    private func reasonText(_ rule: LockRule?) -> String {
        switch rule {
        case .strict: return "a stranger appeared while you were away"
        case .strangerAlways: return "a stranger appeared"
        case .walkAway: return "you walked away"
        case nil: return "lock triggered"
        }
    }

    private func isStrangerLock(_ rule: LockRule?) -> Bool {
        rule == .strict || rule == .strangerAlways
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
