import Foundation
#if canImport(SwiftUI)
import SwiftUI
import AppKit
import AVFoundation
import SpogMacCore

/// State of the on-demand camera preview. The camera never starts on its own.
enum MirrorStatus: Equatable {
    case off
    case requesting
    case starting
    case running
    case denied
    case noCamera
    case failed
}

/// Owns the single camera session and the floating mirror panel.
/// The capture session starts only after an explicit button click and stops
/// whenever the panel is closed. Nothing is recorded, saved, or transmitted.
final class MirrorController: ObservableObject {
    @Published private(set) var status: MirrorStatus = .off
    @Published private(set) var isPanelOpen = false
    @Published private(set) var isMirrored: Bool = true
    @Published private(set) var language: AppLanguage = .current
    @Published private(set) var accent: Color = .primary

    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(label: "com.koika19.spog-mac.mirror")
    private var wantsRunning = false
    private var panel: MirrorPanel?
    private var hosting: NSHostingView<MirrorPanelView>?
    private var onMirrorChange: (Bool) -> Void = { _ in }

    var isCameraOn: Bool {
        status == .running || status == .starting || status == .requesting
    }

    func configure(
        language: AppLanguage,
        accent: Color,
        isMirrored: Bool,
        onMirrorChange: @escaping (Bool) -> Void
    ) {
        self.language = language
        self.accent = accent
        self.onMirrorChange = onMirrorChange
        if self.isMirrored != isMirrored {
            self.isMirrored = isMirrored
        }
        panel?.title = panelTitle
    }

    func setMirrored(_ value: Bool) {
        guard isMirrored != value else { return }
        isMirrored = value
        onMirrorChange(value)
    }

    private var panelTitle: String {
        language == .ru ? "Зеркальце" : "Mirror"
    }

    // MARK: - Camera

    func startCamera() {
        guard !isCameraOn else { return }
        wantsRunning = true
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndStart()
        case .notDetermined:
            status = .requesting
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self, self.wantsRunning else { return }
                    if granted {
                        self.configureAndStart()
                    } else {
                        self.status = .denied
                    }
                }
            }
        case .denied, .restricted:
            status = .denied
        @unknown default:
            status = .denied
        }
    }

    func stopCamera() {
        wantsRunning = false
        if status != .off {
            status = .off
        }
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    private func configureAndStart() {
        status = .starting
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.inputs.isEmpty {
                guard let device = AVCaptureDevice.default(for: .video) else {
                    DispatchQueue.main.async {
                        guard self.wantsRunning else { return }
                        self.status = .noCamera
                    }
                    return
                }
                do {
                    let input = try AVCaptureDeviceInput(device: device)
                    self.session.beginConfiguration()
                    self.session.sessionPreset = .high
                    if self.session.canAddInput(input) {
                        self.session.addInput(input)
                    }
                    self.session.commitConfiguration()
                    if self.session.inputs.isEmpty {
                        DispatchQueue.main.async {
                            guard self.wantsRunning else { return }
                            self.status = .failed
                        }
                        return
                    }
                } catch {
                    DispatchQueue.main.async {
                        guard self.wantsRunning else { return }
                        self.status = .failed
                    }
                    return
                }
            }
            if !self.session.isRunning {
                self.session.startRunning()
            }
            let running = self.session.isRunning
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if self.wantsRunning && running {
                    self.status = .running
                } else {
                    self.status = .off
                    if running {
                        self.sessionQueue.async { [weak self] in
                            self?.session.stopRunning()
                        }
                    }
                }
            }
        }
    }

    // MARK: - Floating panel

    func openPanel() {
        let panel = ensurePanel()
        panel.title = panelTitle
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        isPanelOpen = true
    }

    func closePanel() {
        panel?.close()
    }

    func resetCamera() {
        closePanel()
        stopCamera()
    }

    private func ensurePanel() -> MirrorPanel {
        if let panel { return panel }
        let panel = MirrorPanel(
            contentRect: CGRect(x: 0, y: 0, width: 320, height: 400),
            styleMask: [.titled, .closable, .resizable, .utilityWindow],
            backing: .buffered,
            defer: false
        )
        panel.title = panelTitle
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.minSize = NSSize(width: 260, height: 320)
        panel.maxSize = NSSize(width: 640, height: 760)
        panel.onClose = { [weak self] in
            self?.stopCamera()
            self?.isPanelOpen = false
        }
        let hosting = NSHostingView(rootView: MirrorPanelView(controller: self))
        panel.contentView = hosting
        let restored = panel.setFrameAutosaveName("SpogMirrorPanel")
        if !restored {
            let frame = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
                ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
            let width: CGFloat = 320
            let height: CGFloat = 400
            panel.setFrame(
                CGRect(
                    x: frame.maxX - width - 28,
                    y: frame.maxY - height - 28,
                    width: width,
                    height: height
                ),
                display: false
            )
        }
        self.hosting = hosting
        self.panel = panel
        return panel
    }
}

private final class MirrorPanel: NSPanel {
    var onClose: (() -> Void)?

    override func close() {
        onClose?()
        super.close()
    }
}

// MARK: - Camera preview

private final class MirrorPreviewNSView: NSView {
    let previewLayer = AVCaptureVideoPreviewLayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        previewLayer.videoGravity = .resizeAspectFill
        layer = previewLayer
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func attach(session: AVCaptureSession) {
        if previewLayer.session !== session {
            previewLayer.session = session
        }
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        previewLayer.frame = bounds
        CATransaction.commit()
    }
}

private struct MirrorPreview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> MirrorPreviewNSView {
        let view = MirrorPreviewNSView()
        view.attach(session: session)
        return view
    }

    func updateNSView(_ nsView: MirrorPreviewNSView, context: Context) {
        nsView.attach(session: session)
    }
}

// MARK: - Floating panel view

struct MirrorPanelView: View {
    @ObservedObject var controller: MirrorController

    private func tr(_ ru: String, _ en: String) -> String {
        controller.language == .ru ? ru : en
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            preview
            controls
            Text(tr(
                "Видео не записывается, не сохраняется и никуда не отправляется. При закрытии окна камера выключается.",
                "Video is not recorded, saved, or sent anywhere. Closing the window turns the camera off."
            ))
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(minWidth: 260, minHeight: 320, alignment: .topLeading)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(spacing: 9) {
            IconTile(systemImage: "camera.fill", tint: statusColor, size: 32, cornerRadius: 9)
            VStack(alignment: .leading, spacing: 1) {
                Text(tr("Зеркальце", "Mirror"))
                    .font(.system(size: 15, weight: .bold))
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 7, height: 7)
                    Text(statusTitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var preview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.black.opacity(0.88))
            if controller.status == .running {
                MirrorPreview(session: controller.session)
                    .scaleEffect(x: controller.isMirrored ? -1 : 1, y: 1)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack {
                    HStack {
                        HStack(spacing: 4) {
                            Circle().fill(SpogTheme.positive).frame(width: 7, height: 7)
                            Text(tr("Камера включена", "Camera on"))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.55), in: Capsule())
                        Spacer(minLength: 0)
                    }
                    Spacer(minLength: 0)
                }
                .padding(8)
            } else {
                VStack(spacing: 9) {
                    if controller.status == .requesting || controller.status == .starting {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: statusIcon)
                            .font(.system(size: 28, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.7))
                    }
                    Text(statusMessage)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.82))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 16)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frame(minHeight: 190)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if controller.isCameraOn {
                    Button(tr("Остановить", "Stop camera")) {
                        controller.stopCamera()
                    }
                    .buttonStyle(SoftPillButtonStyle())
                } else {
                    Button(tr("Включить камеру", "Start camera")) {
                        controller.startCamera()
                    }
                    .buttonStyle(PrimaryPillButtonStyle(tint: controller.accent))
                }
                if controller.status == .denied {
                    Button(tr("Настройки камеры", "Camera settings")) {
                        openCameraSettings()
                    }
                    .buttonStyle(SoftPillButtonStyle())
                }
                Spacer(minLength: 0)
            }
            Toggle(tr("Зеркальное отражение", "Mirrored image"), isOn: Binding(
                get: { controller.isMirrored },
                set: { controller.setMirrored($0) }
            ))
            .toggleStyle(.switch)
            .controlSize(.small)
        }
    }

    private var statusColor: Color {
        switch controller.status {
        case .running: return SpogTheme.positive
        case .requesting, .starting: return .secondary
        case .denied, .noCamera, .failed: return SpogTheme.danger
        case .off: return .secondary
        }
    }

    private var statusIcon: String {
        switch controller.status {
        case .denied: return "lock.fill"
        case .noCamera: return "video.slash.fill"
        case .failed: return "exclamationmark.triangle.fill"
        default: return "camera.fill"
        }
    }

    private var statusTitle: String {
        switch controller.status {
        case .running: return tr("Камера включена", "Camera on")
        case .requesting: return tr("Запрос доступа к камере…", "Requesting camera access…")
        case .starting: return tr("Запуск камеры…", "Starting camera…")
        case .denied: return tr("Нет доступа к камере", "Camera access denied")
        case .noCamera: return tr("Камера не найдена", "No camera found")
        case .failed: return tr("Не удалось запустить", "Could not start")
        case .off: return tr("Камера выключена", "Camera off")
        }
    }

    private var statusMessage: String {
        switch controller.status {
        case .denied:
            return tr(
                "Разрешите доступ в Настройках macOS → Конфиденциальность и безопасность → Камера.",
                "Allow access in macOS Settings → Privacy & Security → Camera."
            )
        case .noCamera:
            return tr("Подключённая камера не найдена.", "No connected camera was found.")
        case .failed:
            return tr("Не удалось запустить камеру. Попробуйте ещё раз.", "Could not start the camera. Try again.")
        case .requesting, .starting:
            return tr("Подождите немного…", "One moment…")
        case .off, .running:
            return tr(
                "Камера выключена. Нажмите «Включить камеру», чтобы увидеть предпросмотр.",
                "The camera is off. Press “Start camera” to see the preview."
            )
        }
    }

    private func openCameraSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
            NSWorkspace.shared.open(url)
        }
    }
}

// MARK: - Main window section

struct MirrorSectionView: View {
    @ObservedObject var controller: MirrorController
    let accent: Color

    private func tr(_ ru: String, _ en: String) -> String {
        controller.language == .ru ? ru : en
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(tr("Зеркальце", "Mirror"))
                        .font(.system(size: 25, weight: .bold))
                    Text(tr(
                        "Быстрый предпросмотр камеры, который включается только по нажатию.",
                        "A quick camera preview that starts only when you click."
                    ))
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        IconTile(systemImage: "camera.fill", tint: controller.status == .running ? SpogTheme.positive : accent, size: 42, cornerRadius: 12)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(controller.status == .running
                                 ? tr("Камера включена", "Camera on")
                                 : tr("Камера выключена", "Camera off"))
                                .font(.system(size: 15, weight: .semibold))
                            Text(controller.isPanelOpen
                                 ? tr("Окно зеркальца открыто.", "The mirror window is open.")
                                 : tr("Окно зеркальца закрыто.", "The mirror window is closed."))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        if controller.isCameraOn {
                            Button(tr("Остановить камеру", "Stop camera")) {
                                controller.stopCamera()
                            }
                            .buttonStyle(SoftPillButtonStyle())
                        }
                        Button(controller.isPanelOpen
                               ? tr("Показать зеркальце", "Show mirror")
                               : tr("Открыть зеркальце", "Open mirror")) {
                            controller.openPanel()
                        }
                        .buttonStyle(PrimaryPillButtonStyle(tint: accent))
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        privacyPoint(
                            "camera.fill",
                            tr("Камера включается только кнопкой и выключается при закрытии окна.", "The camera starts only from a button and stops when the window closes.")
                        )
                        privacyPoint(
                            "eye.slash.fill",
                            tr("Видео не записывается, не сохраняется и не отправляется в сеть.", "Video is not recorded, saved, or sent over the network.")
                        )
                        privacyPoint(
                            "checkmark.shield.fill",
                            tr("macOS спросит разрешение на камеру при первом включении.", "macOS asks for camera permission the first time you start it.")
                        )
                    }

                    Toggle(tr("Зеркальное отражение", "Mirrored image"), isOn: Binding(
                        get: { controller.isMirrored },
                        set: { controller.setMirrored($0) }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
                .glassCard(padding: 16, radius: 14)
            }
            .padding(28)
            .frame(maxWidth: 760, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func privacyPoint(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 18)
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
#endif
