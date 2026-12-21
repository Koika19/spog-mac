import SwiftUI
import AVFoundation


/// A simple view that shows a live camera preview after the user taps a button.
/// The camera is accessed only on demand and the preview is displayed in a small window.
struct MirrorView: View {
    @State private var showingPreview = false
    @State private var permissionGranted = false
    @State private var errorMessage: String?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: requestAndShow) {
                Text("Показать камеру / Show Camera")
            }
            .disabled(showingPreview)
            
            if let errorMessage {
                Text(errorMessage)
                    .foregroundColor(.red)
                    .font(.caption)
            }
            
            if showingPreview && permissionGranted {
                CameraPreview()
                    .frame(minWidth: 200, minHeight: 150)
                    .cornerRadius(8)
            }
        }
    }
    
    private func requestAndShow() {
        // Request camera permission only when the user initiates the action.
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async {
                if granted {
                    self.permissionGranted = true
                    self.showingPreview = true
                } else {
                    self.errorMessage = "Доступ к камере отклонён / Camera access denied."
                }
            }
        }
    }
}

/// A SwiftUI wrapper around `AVCaptureVideoPreviewLayer` for macOS.
struct CameraPreview: NSViewRepresentable {
    // Coordinator to manage the AVCaptureSession lifecycle.
    class Coordinator {
        var session: AVCaptureSession?
    }
    
    func makeCoordinator() -> Coordinator {
        return Coordinator()
    }
    
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        // Set up capture session.
        let session = AVCaptureSession()
        session.sessionPreset = .photo
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else {
            return view
        }
        if session.canAddInput(input) {
            session.addInput(input)
        }
        let previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.frame = view.bounds
        previewLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        view.layer = previewLayer
        view.wantsLayer = true
        // Store session in coordinator to keep it alive and allow proper teardown.
        context.coordinator.session = session
        session.startRunning()
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {
        // No dynamic updates needed.
    }
    
    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        // Stop the capture session when the view is removed.
        coordinator.session?.stopRunning()
        coordinator.session = nil
    }
}
