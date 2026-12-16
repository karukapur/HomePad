import Foundation
import CoreImage
import Vision
import AVFoundation

struct CameraFrame: Encodable {
    let jpeg: Data
    let faces: Int?
    let captured: TimeInterval
    static func encode(_ image: CIImage, detect: Bool, context: CIContext) throws -> CameraFrame {
        var faces: Int?
        if detect {
            let request = VNDetectFaceRectanglesRequest()
            try VNImageRequestHandler(ciImage: image).perform([request])
            faces = request.results?.count
        }
        guard let data = context.jpegRepresentation(of: image, colorSpace: CGColorSpaceCreateDeviceRGB()),
              data.count <= 2_000_000 else { throw URLError(.cannotDecodeContentData) }
        return CameraFrame(jpeg: data, faces: faces, captured: ProcessInfo.processInfo.systemUptime)
    }
}

#if os(iOS)
final class CameraCapture: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let queue = DispatchQueue(label: "PadDock.camera", qos: .userInitiated)
    private let session = AVCaptureSession()
    private let context = CIContext(options: [.cacheIntermediates: false])
    private var previous = 0.0
    private var detect = false
    private var rate = 1
    private var observers = [NSObjectProtocol]()
    private let publish: @MainActor (CameraFrame?) -> Void

    init(publish: @escaping @MainActor (CameraFrame?) -> Void) {
        self.publish = publish
    }

    func start(front: Bool, hd: Bool, fps: Int, faces: Bool, orientation: AVCaptureVideoOrientation) {
        queue.async { [self] in
            let preset: AVCaptureSession.Preset = hd ? .hd1280x720 : .vga640x480
            let output = AVCaptureVideoDataOutput()
            guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized,
                  let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: front ? .front : .back),
                  let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input)
            else { finish(); return }
            session.addInput(input)
            guard session.canSetSessionPreset(preset), session.canAddOutput(output) else { finish(); return }
            session.sessionPreset = preset
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: queue)
            session.addOutput(output)
            output.connection(with: .video)?.videoOrientation = orientation
            detect = faces
            rate = fps
            for name in [AVCaptureSession.wasInterruptedNotification, AVCaptureSession.runtimeErrorNotification] {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: session, queue: nil) { [weak self] _ in
                    self?.finish()
                })
            }
            session.startRunning()
            if !session.isRunning { finish() }
        }
    }

    func stop() {
        queue.async { [self] in
            for observer in observers { NotificationCenter.default.removeObserver(observer) }
            observers.removeAll()
            session.stopRunning()
        }
    }

    private func finish() {
        Task { @MainActor in publish(nil) }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let state = ProcessInfo.processInfo.thermalState
        guard state != .critical else { finish(); return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - previous >= 1 / Double(state == .serious ? 1 : rate),
              let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        previous = now
        let frame = try? CameraFrame.encode(CIImage(cvPixelBuffer: buffer), detect: detect && state != .serious, context: context)
        Task { @MainActor in publish(frame) }
    }
}
#endif
