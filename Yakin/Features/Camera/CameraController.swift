@preconcurrency import AVFoundation
import Foundation

/// Owns the capture session. All session work happens on `queue`, never on the main thread
/// (startRunning blocks). Marked @unchecked Sendable because every mutable state access is
/// confined to that serial queue.
final class CameraController: NSObject, @unchecked Sendable {
    enum CameraError: Error {
        case unavailable
        case captureFailed
    }

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "app.yakin.camera")
    private let photoOutput = AVCapturePhotoOutput()
    private var input: AVCaptureDeviceInput?
    private var isConfigured = false
    private var pendingCapture: CheckedContinuation<Data, any Error>?

    /// The simulator and some iPads have no camera; the UI then offers only the gallery.
    static var isAvailable: Bool {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil
            || AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) != nil
    }

    static func requestAccess() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: .video)
        default: false
        }
    }

    func start() {
        queue.async { [self] in
            if !isConfigured { configure(position: .back) }
            if !session.isRunning { session.startRunning() }
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
        }
    }

    func flip() {
        queue.async { [self] in
            let next: AVCaptureDevice.Position = input?.device.position == .back ? .front : .back
            configure(position: next)
        }
    }

    /// Captures a photo and returns its file data (HEIC or JPEG).
    func capture() async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { [self] in
                guard session.isRunning, pendingCapture == nil else {
                    continuation.resume(throwing: CameraError.unavailable)
                    return
                }
                pendingCapture = continuation
                let settings = AVCapturePhotoSettings()
                settings.flashMode = .off
                photoOutput.capturePhoto(with: settings, delegate: self)
            }
        }
    }

    private func configure(position: AVCaptureDevice.Position) {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let newInput = try? AVCaptureDeviceInput(device: device) else { return }
        session.beginConfiguration()
        session.sessionPreset = .photo
        if let input { session.removeInput(input) }
        if session.canAddInput(newInput) {
            session.addInput(newInput)
            input = newInput
        }
        if !session.outputs.contains(photoOutput), session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
            photoOutput.maxPhotoQualityPrioritization = .balanced
        }
        session.commitConfiguration()
        isConfigured = true
    }
}

extension CameraController: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        let result: Result<Data, any Error>
        if let error {
            result = .failure(error)
        } else if let data = photo.fileDataRepresentation() {
            result = .success(data)
        } else {
            result = .failure(CameraError.captureFailed)
        }
        queue.async { [self] in
            pendingCapture?.resume(with: result)
            pendingCapture = nil
        }
    }
}
