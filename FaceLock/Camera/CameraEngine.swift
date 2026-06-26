import AVFoundation
import CoreVideo
import QuartzCore
import os

/// Owns the capture session and emits camera frames at a throttled rate so the
/// rest of the pipeline isn't doing Vision work 30 times a second.
final class CameraEngine: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let logger = Logger(subsystem: "com.ishaanpandey.facelock", category: "camera")

    let session = AVCaptureSession()
    private let output = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "facelock.camera.frames")

    /// Target processing rate. Frames in between are dropped to save battery.
    var targetFPS: Double = 4
    private var lastEmit: CFTimeInterval = 0
    private var configured = false

    /// Invoked on a background queue for each accepted frame.
    var onFrame: ((CVPixelBuffer) -> Void)?

    static var authorizationStatus: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .video)
    }

    static func requestAccess() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .video)
    }

    func start() {
        guard CameraEngine.authorizationStatus == .authorized else {
            logger.error("start() called without camera authorization")
            return
        }
        configureIfNeeded()
        queue.async { [weak self] in
            guard let self, !self.session.isRunning else { return }
            self.session.startRunning()
            self.logger.info("capture session started")
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
            self.logger.info("capture session stopped")
        }
    }

    private func configureIfNeeded() {
        guard !configured else { return }
        session.beginConfiguration()
        session.sessionPreset = .medium

        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
            ?? AVCaptureDevice.default(for: .video)
        guard let device,
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            logger.error("no camera input available")
            session.commitConfiguration()
            return
        }
        session.addInput(input)

        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        if session.canAddOutput(output) { session.addOutput(output) }

        session.commitConfiguration()
        configured = true
    }

    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        guard now - lastEmit >= 1.0 / targetFPS else { return }
        lastEmit = now
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        onFrame?(pixelBuffer)
    }
}
