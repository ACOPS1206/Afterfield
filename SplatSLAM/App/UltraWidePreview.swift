import AVFoundation
import SwiftUI
import UIKit

/// Owns the physical ultra-wide camera only while ARKit is paused.
final class UltraWidePreviewCapture {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "Afterfield.ultra-wide-preview", qos: .userInitiated)

    static var device: AVCaptureDevice? {
        AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: .back)
    }

    func start(completion: @escaping (Bool) -> Void) {
        queue.async {
            let started = self.configureAndStart()
            DispatchQueue.main.async { completion(started) }
        }
    }

    private func configureAndStart() -> Bool {
        guard let camera = Self.device,
              let input = try? AVCaptureDeviceInput(device: camera) else { return false }
        session.beginConfiguration()
        session.sessionPreset = .high
        let canAdd = session.canAddInput(input)
        if canAdd { session.addInput(input) }
        session.commitConfiguration()
        guard canAdd else { return false }
        session.startRunning()
        return session.isRunning
    }

    func stop(completion: @escaping () -> Void) {
        queue.async {
            if self.session.isRunning { self.session.stopRunning() }
            DispatchQueue.main.async { completion() }
        }
    }
}

struct UltraWidePreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.videoGravity = .resizeAspect
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {
        let layer = view.previewLayer
        if layer.session !== session { layer.session = session }
        if let connection = layer.connection, connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
    }
}
