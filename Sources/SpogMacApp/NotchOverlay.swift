import Foundation
#if canImport(SwiftUI)
import SwiftUI
import AppKit
import Combine
import ApplicationServices
import SpogMacCore

enum NotchDestination: CaseIterable {
    case home
    case planner
    case focus
    case notes
    case work
    case clipboard
    case settings
    
    var titleKey: String {
        switch self {
        case .home: return "Главная"
        case .planner: return "Планер"
        case .focus: return "Фокус"
        case .notes: return "Заметки"
        case .work: return "Работа"
        case .clipboard: return "Буфер"
        case .settings: return "Настройки"
        }
    }
    
    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .planner: return "checklist"
        case .focus: return "timer"
        case .notes: return "note.text"
        case .work: return "briefcase.fill"
        case .clipboard: return "doc.on.clipboard"
        case .settings: return "gearshape.fill"
        }
    }
    
    var titleKeyEn: String {
        switch self {
        case .home: return "Home"
        case .planner: return "Planner"
        case .focus: return "Focus"
        case .notes: return "Notes"
        case .work: return "Work"
        case .clipboard: return "Clipboard"
        case .settings: return "Settings"
        }
    }
    
    var appSection: AppSection {
        switch self {
        case .home: return .home
        case .planner: return .planner
        case .focus: return .focus
        case .notes: return .notes
        case .work: return .work
        case .clipboard: return .clipboard
        case .settings: return .settings
        }
    }
}

struct NotchTaskSummary: Identifiable, Equatable {
    let id: UUID
    let title: String
    let course: String
    let due: String
}

struct NotchModuleAvailability: Equatable {
    var focus = true
    var planner = true
    var notes = true
    var work = true
    var clipboard = true
    /// True while clipboard history is recording (enabled and not paused).
    var clipboardActive = false
}

@MainActor
final class NotchModel: ObservableObject {
    @Published var isExpanded = false
    @Published var isPinned = false
    @Published var language: AppLanguage = .current
    @Published var accent: Color = .accentColor
    @Published var focusRunning = false
    @Published var focusRemainingSeconds = 25 * 60
    @Published var focusTotalSeconds = 25 * 60
    @Published var focusPhaseTitle = ""
    @Published var focusTaskTitle = ""
    @Published var tasks: [NotchTaskSummary] = []
    @Published var now = Date()
    @Published var accessibilityNeeded = false
    @Published var isEditingText = false
    @Published var modules = NotchModuleAvailability()
    @Published var activeTab: NotchDestination = .home
    /// Measured hardware notch size on the panel's screen, or the fallback pill.
    @Published var notchSize = CGSize(
        width: NotchGeometry.fallbackPillWidth,
        height: NotchGeometry.fallbackPillHeight
    )
    /// True when the screen has a hardware notch the collapsed pill hides behind.
    @Published var hasNotch = false

    var onToggleFocus: () -> Void = {}
    var onOpen: (NotchDestination) -> Void = { _ in }
    var onSaveNote: (String) -> String? = { _ in nil }
    var onRequestAccessibility: () -> Void = {}
    var onCollapse: () -> Void = {}
    var onSwitchTab: (NotchDestination) -> Void = { _ in }
}

private final class NotchPanel: NSPanel {
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}

/// Shared tap context so the event-tap callback never touches main-actor state.
/// Swipe detection runs on the tap thread; only a completed flick hops to main.
private final class NotchEventTapContext: @unchecked Sendable {
    weak var controller: NotchController?
    private let lock = NSLock()
    private var detector = NotchSwipeDetector()
    private var isEnabled = false

    func setEnabled(_ value: Bool) {
        lock.lock()
        isEnabled = value
        if !value { detector.reset() }
        lock.unlock()
    }

    func consume(_ event: CGEvent) -> Bool {
        let isContinuous = event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0
        let momentum = event.getIntegerValueField(.scrollWheelEventMomentumPhase)
        let phase = event.getIntegerValueField(.scrollWheelEventScrollPhase)
        let deltaX = CGFloat(event.getDoubleValueField(.scrollWheelEventPointDeltaAxis2))
        let deltaY = CGFloat(event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1))
        let rawTimestamp = event.timestamp
        let timestamp = rawTimestamp > 0 ? Double(rawTimestamp) / 1_000_000_000 : ProcessInfo.processInfo.systemUptime
        lock.lock()
        defer { lock.unlock() }
        guard isEnabled else { return false }
        return detector.consume(
            deltaX: deltaX,
            deltaY: deltaY,
            phase: phase,
            momentumPhase: momentum,
            isContinuous: isContinuous,
            timestamp: timestamp
        )
    }
}

/// Owns the floating notch-style panel and global trigger monitoring.
@MainActor
final class NotchController: ObservableObject {
    let model = NotchModel()
    @Published private(set) var accessibilityTrusted = AXIsProcessTrusted()
    /// True when global input observation for the trackpad trigger is actually installed.
    @Published private(set) var gestureTapInstalled = false

    private var settings = NotchSettings()
    private var panel: NotchPanel?
    private var hostView: NSHostingView<NotchIslandView>?
    private var pollTimer: Timer?
    private var expandWorkItem: DispatchWorkItem?
    private var hideWorkItem: DispatchWorkItem?
    private var resignKeyObserver: NSObjectProtocol?
    private var isStarted = false
    private var suppressHoverUntilExit = false

    // Global event tap for the experimental trackpad trigger.
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var tapContext: NotchEventTapContext?
    private var lastAccessibilityCheck = Date.distantPast

    init() {
        model.onCollapse = { [weak self] in
            self?.collapse()
        }
    }

    deinit {
        pollTimer?.invalidate()
        expandWorkItem?.cancel()
        hideWorkItem?.cancel()
        if let resignKeyObserver {
            NotificationCenter.default.removeObserver(resignKeyObserver)
        }
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            CFMachPortInvalidate(eventTap)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
    }

    func configure(
        language: AppLanguage,
        accent: Color,
        onToggleFocus: @escaping () -> Void,
        onOpen: @escaping (NotchDestination) -> Void,
        onSaveNote: @escaping (String) -> String?,
        onRequestAccessibility: @escaping () -> Void,
        onSwitchTab: @escaping (NotchDestination) -> Void
    ) {
        model.language = language
        model.accent = accent
        model.onToggleFocus = onToggleFocus
        model.onOpen = onOpen
        model.onSaveNote = onSaveNote
        model.onRequestAccessibility = onRequestAccessibility
        model.onSwitchTab = onSwitchTab
    }

    func updateContent(
        language: AppLanguage,
        accent: Color,
        focusRunning: Bool,
        focusRemainingSeconds: Int,
        focusTotalSeconds: Int,
        focusPhaseTitle: String,
        focusTaskTitle: String,
        tasks: [NotchTaskSummary],
        now: Date,
        modules: NotchModuleAvailability
    ) {
        if model.language != language { model.language = language }
        if model.accent != accent { model.accent = accent }
        if model.focusRunning != focusRunning { model.focusRunning = focusRunning }
        if model.focusRemainingSeconds != focusRemainingSeconds { model.focusRemainingSeconds = focusRemainingSeconds }
        if model.focusTotalSeconds != focusTotalSeconds { model.focusTotalSeconds = focusTotalSeconds }
        if model.focusPhaseTitle != focusPhaseTitle { model.focusPhaseTitle = focusPhaseTitle }
        if model.focusTaskTitle != focusTaskTitle { model.focusTaskTitle = focusTaskTitle }
        if model.tasks != tasks { model.tasks = tasks }
        if model.modules != modules { model.modules = modules }
        // Refresh the clock once a minute without publishing every second.
        if abs(model.now.timeIntervalSince(now)) > 20 { model.now = now }
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        ensurePanel()
        if settings.isEnabled {
            panel?.orderFrontRegardless()
        }
        refreshAccessibility()
        syncEventTap()
        updatePollTimer()
    }

    func setSettings(_ newSettings: NotchSettings) {
        settings = newSettings
        refreshAccessibility()
        if !newSettings.isEnabled {
            cancelExpand()
            cancelHide()
            if model.isExpanded { collapse(animated: false) }
            panel?.orderOut(nil)
        } else if isStarted {
            ensurePanel()
            panel?.orderFrontRegardless()
        }
        syncEventTap()
        updatePollTimer()
    }

    func refreshAccessibility() {
        lastAccessibilityCheck = Date()
        let trusted = AXIsProcessTrusted()
        if accessibilityTrusted != trusted { accessibilityTrusted = trusted }
        let tapInstalled = eventTap != nil
        if gestureTapInstalled != tapInstalled { gestureTapInstalled = tapInstalled }
        if settings.isEnabled && settings.isTriggerEnabled(.fourFingerSwipe) {
            let needed = !trusted || !tapInstalled
            if model.accessibilityNeeded != needed { model.accessibilityNeeded = needed }
        } else if model.accessibilityNeeded {
            model.accessibilityNeeded = false
        }
    }

    func requestAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        refreshAccessibility()
    }

    /// Menu command and the "Show now" button: opens pinned so it never vanishes
    /// while the pointer is far from the top edge.
    func expandOnCurrentScreen() {
        expand(on: currentScreen(), sticky: true)
    }

    private func currentScreen() -> NSScreen? {
        let point = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
    }

    private func screen(containing point: CGPoint) -> NSScreen? {
        NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) }
    }

    // MARK: - Panel lifecycle

    /// Hardware notch size of the screen, or nil when it has no notch.
    private func notchSize(for screen: NSScreen) -> CGSize? {
        let top = screen.safeAreaInsets.top
        guard top > 0 else { return nil }
        let left = screen.auxiliaryTopLeftArea?.width ?? 0
        let right = screen.auxiliaryTopRightArea?.width ?? 0
        let measured = screen.frame.width - left - right
        let width: CGFloat
        if left > 0, right > 0, measured > 40, measured < screen.frame.width * 0.5 {
            width = measured
        } else {
            // Conservative width that stays inside the physical cutout.
            width = 160
        }
        return CGSize(width: width, height: top)
    }

    private func movePanel(to target: NSScreen) {
        guard let panel else { return }
        let expanded = NotchGeometry.panelRect(in: target.frame, expanded: true)
        if panel.frame != expanded {
            panel.setFrame(expanded, display: true)
        }
        if let size = notchSize(for: target) {
            if model.notchSize != size { model.notchSize = size }
            if !model.hasNotch { model.hasNotch = true }
        } else {
            let fallback = CGSize(width: NotchGeometry.fallbackPillWidth, height: NotchGeometry.fallbackPillHeight)
            if model.notchSize != fallback { model.notchSize = fallback }
            if model.hasNotch { model.hasNotch = false }
        }
    }

    private func ensurePanel() {
        guard panel == nil else { return }
        let home = NSScreen.screens.first { notchSize(for: $0) != nil }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let initial = home.map { NotchGeometry.panelRect(in: $0.frame, expanded: true) }
            ?? CGRect(x: 0, y: 0, width: NotchGeometry.maxExpandedWidth, height: NotchGeometry.expandedHeight)
        let panel = NotchPanel(
            contentRect: initial,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.ignoresMouseEvents = true
        panel.alphaValue = 1
        panel.onCancel = { [weak self] in
            self?.collapse()
        }

        let host = NSHostingView(rootView: NotchIslandView(model: model))
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        self.hostView = host
        self.panel = panel
        if let home { movePanel(to: home) }
        resignKeyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.model.isExpanded, !self.model.isPinned else { return }
                self.collapse()
            }
        }
    }

    /// - Parameter sticky: opens the island pinned. Used for remote triggers
    ///   (corners, swipe, menu) where the pointer starts far from the top panel.
    ///   The panel window is permanently on screen with its full expanded frame;
    ///   only the SwiftUI backdrop morphs from the collapsed notch pill to the
    ///   island and back. Because the view stays rendered, every expand and
    ///   collapse is a real transition instead of a window appearing/disappearing.
    func expand(on screen: NSScreen? = nil, sticky: Bool = false) {
        guard settings.isEnabled else { return }
        ensurePanel()
        guard let panel, let target = screen ?? currentScreen() ?? NSScreen.screens.first else { return }
        cancelExpand()
        cancelHide()
        if model.isExpanded {
            if sticky { model.isPinned = true }
            panel.orderFrontRegardless()
            return
        }
        movePanel(to: target)
        panel.ignoresMouseEvents = false
        panel.orderFrontRegardless()
        model.isPinned = sticky
        model.isExpanded = true
    }

    func collapse(animated: Bool = true) {
        cancelExpand()
        cancelHide()
        suppressHoverUntilExit = true
        guard let panel else { return }
        guard model.isExpanded else { return }
        model.isExpanded = false
        model.isPinned = false
        model.isEditingText = false
        panel.ignoresMouseEvents = true
        // Never leave an invisible collapsed panel holding keyboard focus.
        if panel.isKeyWindow {
            panel.resignKey()
            if let main = NSApp.mainWindow, main !== panel {
                main.makeKey()
            }
        }
    }

    // MARK: - Poll timer

    private func updatePollTimer() {
        let interval: TimeInterval?
        if settings.isEnabled && settings.hasHoverTrigger {
            interval = 0.06
        } else if settings.isEnabled && settings.isTriggerEnabled(.fourFingerSwipe) {
            interval = 0.5
        } else {
            interval = nil
        }
        guard let interval else {
            pollTimer?.invalidate()
            pollTimer = nil
            return
        }
        if let existing = pollTimer, abs(existing.timeInterval - interval) < 0.001 { return }
        pollTimer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.poll()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    private func poll() {
        guard settings.isEnabled else { return }
        let point = NSEvent.mouseLocation
        let hoveredScreen = screen(containing: point)

        if settings.hasHoverTrigger {
            if model.isExpanded {
                if model.isPinned || model.isEditingText {
                    cancelHide()
                } else if let panel, panel.isVisible,
                          panel.frame.insetBy(dx: -6, dy: -6).contains(point) {
                    cancelHide()
                } else if let hoveredScreen,
                          NotchGeometry.isHovered(point: point, in: hoveredScreen.frame, triggers: settings.triggers) {
                    cancelHide()
                } else {
                    scheduleHide()
                }
            } else if suppressHoverUntilExit {
                // After closing (Esc, close button, hover-out) do not reopen
                // until the pointer has left every trigger zone once.
                let stillInZone = hoveredScreen.map {
                    NotchGeometry.hoveredTrigger(point: point, in: $0.frame, triggers: settings.triggers) != nil
                } ?? false
                if !stillInZone { suppressHoverUntilExit = false }
                cancelExpand()
            } else if let hoveredScreen,
                      let trigger = NotchGeometry.hoveredTrigger(point: point, in: hoveredScreen.frame, triggers: settings.triggers) {
                scheduleExpand(on: hoveredScreen, trigger: trigger)
            } else {
                cancelExpand()
            }
        }

        // Keep Accessibility status fresh while the gesture trigger is enabled.
        if settings.isTriggerEnabled(.fourFingerSwipe), Date().timeIntervalSince(lastAccessibilityCheck) > 0.75 {
            refreshAccessibility()
            if accessibilityTrusted && eventTap == nil {
                syncEventTap()
            }
        }
    }

    private func scheduleExpand(on screen: NSScreen, trigger: NotchTrigger) {
        guard expandWorkItem == nil else { return }
        let sticky = !NotchGeometry.zoneTouchesPanel(for: trigger, in: screen.frame)
        let work = DispatchWorkItem { [weak self, weak screen] in
            Task { @MainActor in
                guard let self else { return }
                // Always clear the pending item first: leaving it set would
                // block every later hover expansion.
                self.expandWorkItem = nil
                guard self.settings.isEnabled, !self.model.isExpanded, let screen else { return }
                self.expand(on: screen, sticky: sticky)
            }
        }
        expandWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
    }

    private func cancelExpand() {
        expandWorkItem?.cancel()
        expandWorkItem = nil
    }

    private func scheduleHide() {
        guard hideWorkItem == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.hideWorkItem = nil
                guard self.model.isExpanded, !self.model.isPinned, !self.model.isEditingText else { return }
                if let panel = self.panel, panel.frame.insetBy(dx: -6, dy: -6).contains(NSEvent.mouseLocation) {
                    return
                }
                self.collapse()
            }
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.52, execute: work)
    }

    private func cancelHide() {
        hideWorkItem?.cancel()
        hideWorkItem = nil
    }

    // MARK: - Trackpad gesture trigger

    private func syncEventTap() {
        let shouldInstall = settings.isEnabled && settings.isTriggerEnabled(.fourFingerSwipe) && accessibilityTrusted
        if shouldInstall {
            installEventTapIfNeeded()
        } else {
            tearDownEventTap()
        }
        updateTapContextEnabled()
    }

    private func updateTapContextEnabled() {
        let shouldListen = settings.isEnabled && settings.isTriggerEnabled(.fourFingerSwipe) && eventTap != nil
        tapContext?.setEnabled(shouldListen)
    }

    private func tearDownEventTap() {
        guard let eventTap else { return }
        CGEvent.tapEnable(tap: eventTap, enable: false)
        CFMachPortInvalidate(eventTap)
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        self.eventTap = nil
        self.runLoopSource = nil
        self.tapContext = nil
        if gestureTapInstalled { gestureTapInstalled = false }
        if model.accessibilityNeeded { model.accessibilityNeeded = false }
    }

    private func installEventTapIfNeeded() {
        guard eventTap == nil else { return }
        let context = NotchEventTapContext()
        context.controller = self
        let mask = (1 << CGEventType.scrollWheel.rawValue) as CGEventMask
        let userInfo = Unmanaged.passUnretained(context).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: NotchController.eventTapCallback,
            userInfo: userInfo
        ) else {
            if gestureTapInstalled { gestureTapInstalled = false }
            if !model.accessibilityNeeded { model.accessibilityNeeded = true }
            return
        }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        eventTap = tap
        runLoopSource = source
        tapContext = context
        if gestureTapInstalled != true { gestureTapInstalled = true }
        if model.accessibilityNeeded { model.accessibilityNeeded = false }
    }

    private nonisolated static let eventTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else {
            return Unmanaged.passUnretained(event)
        }
        let context = Unmanaged<NotchEventTapContext>.fromOpaque(userInfo).takeUnretainedValue()
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            DispatchQueue.main.async {
                context.controller?.handleTapDisabled()
            }
            return Unmanaged.passUnretained(event)
        }
        guard type == .scrollWheel else {
            return Unmanaged.passUnretained(event)
        }
        if context.consume(event) {
            DispatchQueue.main.async {
                context.controller?.handleSwipeTriggered(from: context)
            }
        }
        return Unmanaged.passUnretained(event)
    }

    fileprivate func handleTapDisabled() {
        refreshAccessibility()
        let shouldInstall = settings.isEnabled && settings.isTriggerEnabled(.fourFingerSwipe) && accessibilityTrusted
        if shouldInstall {
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            } else {
                syncEventTap()
            }
        }
    }

    fileprivate func handleSwipeTriggered(from context: NotchEventTapContext) {
        guard context === tapContext,
              settings.isEnabled,
              settings.isTriggerEnabled(.fourFingerSwipe),
              !model.isExpanded else { return }
        expand(on: currentScreen(), sticky: true)
    }
}

// MARK: - SwiftUI island

private struct NotchIslandShape: Shape {
    var bottomRadius: CGFloat = 24

    var animatableData: CGFloat {
        get { bottomRadius }
        set { bottomRadius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let r = min(bottomRadius, rect.width / 2, rect.height / 2)
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - r, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY - r),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )
        path.closeSubpath()
        return path
    }
}

struct NotchIslandView: View {
    @ObservedObject var model: NotchModel
    @State private var noteText = ""
    @State private var noteSaved = false
    @State private var noteError: String?
    @FocusState private var noteFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func tr(_ ru: String, _ en: String) -> String {
        model.language == .ru ? ru : en
    }

    private var clockText: String {
        model.now.formatted(.dateTime.hour().minute())
    }

    private var dateText: String {
        let locale = Locale(identifier: model.language == .ru ? "ru_RU" : "en_US")
        return model.now.formatted(
            Date.FormatStyle()
                .weekday(.abbreviated)
                .day()
                .month(.abbreviated)
                .locale(locale)
        )
    }

    private var focusProgress: Double {
        guard model.focusTotalSeconds > 0 else { return 0 }
        let elapsed = model.focusTotalSeconds - model.focusRemainingSeconds
        return min(max(Double(elapsed) / Double(model.focusTotalSeconds), 0), 1)
    }

    private var focusTimeText: String {
        let clamped = max(model.focusRemainingSeconds, 0)
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }

    private var geometryAnimation: Animation? {
        guard !reduceMotion else { return nil }
        return model.isExpanded
            ? .spring(response: 0.42, dampingFraction: 0.84)
            : .spring(response: 0.34, dampingFraction: 0.92)
    }

    private var contentAnimation: Animation? {
        guard !reduceMotion else { return nil }
        return model.isExpanded
            ? .easeOut(duration: 0.2).delay(0.07)
            : .easeIn(duration: 0.08)
    }

    var body: some View {
        GeometryReader { proxy in
            let expanded = model.isExpanded
            let pillWidth = min(model.notchSize.width, proxy.size.width)
            let pillHeight = min(model.notchSize.height, proxy.size.height)
            ZStack(alignment: .top) {
                // Pure black backdrop flush with the top edge. On notched Macs
                // the collapsed pill is exactly the hardware notch size, so it
                // is invisible until it morphs down into the island.
                NotchIslandShape(bottomRadius: expanded ? 26 : min(10, pillHeight / 2))
                    .fill(Color.black)
                    .frame(
                        width: expanded ? proxy.size.width : pillWidth,
                        height: expanded ? proxy.size.height : pillHeight
                    )
                    .frame(maxWidth: .infinity, alignment: .center)
                    .opacity(expanded || model.hasNotch ? 1 : 0)
                    .animation(geometryAnimation, value: expanded)

                VStack(spacing: 0) {
                    header
                    
                    // Tab bar
                    tabBar
                        .padding(.horizontal, 8)
                        .padding(.top, 6)
                        .padding(.bottom, 6)
                    
                    // Content area
                    if expanded {
                        VStack(spacing: 8) {
                            tabContent
                                .padding(.horizontal, 16)
                                .padding(.bottom, 12)
                        }
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                .opacity(expanded ? 1 : 0)
                .offset(y: expanded ? 0 : -8)
                .allowsHitTesting(expanded)
                .accessibilityHidden(!expanded)
                .animation(contentAnimation, value: expanded)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
        }
        .environment(\.colorScheme, .dark)
        .tint(model.accent)
        .onChange(of: model.isExpanded) { expanded in
            if !expanded {
                noteSaved = false
                noteError = nil
                noteFocused = false
                model.isEditingText = false
            }
        }
        .onChange(of: noteFocused) { focused in
            model.isEditingText = focused
            if !focused {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    Task { @MainActor in
                        if !model.isExpanded {
                            noteFocused = false
                        }
                    }
                }
            }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(NotchDestination.allCases, id: \.self) { destination in
                let isActive = model.activeTab == destination
                Button {
                    model.activeTab = destination
                    model.onSwitchTab(destination)
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: destination.icon)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(isActive ? model.accent : Color.white.opacity(0.6))
                        
                        Text(tr(destination.titleKey, destination.titleKeyEn))
                            .font(.system(size: 8, weight: .medium))
                            .foregroundStyle(isActive ? model.accent : Color.white.opacity(0.6))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .background(
                        isActive ? model.accent.opacity(0.15) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tr(destination.titleKey, destination.titleKeyEn))
            }
        }
        .padding(.horizontal, 2)
    }
    
    private var tabContent: some View {
        Group {
            switch model.activeTab {
            case .home:
                homeTabContent
            case .planner:
                plannerTabContent
            case .focus:
                focusTabContent
            case .notes:
                notesTabContent
            case .work:
                workTabContent
            case .clipboard:
                clipboardTabContent
            case .settings:
                settingsTabContent
            }
        }
    }
    
    private var homeTabContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !model.tasks.isEmpty {
                Text(tr("Ближайшие задачи", "Upcoming tasks"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                
                ForEach(model.tasks.prefix(3)) { task in
                    HStack {
                        Text(task.title)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer()
                        Text(task.due)
                            .font(.system(size: 9, weight: .regular))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
            
            if model.modules.clipboard && model.modules.clipboardActive {
                HStack {
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(model.accent)
                    Text(tr("Буфер обмена активен", "Clipboard history is on"))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white)
                    Spacer()
                    Button {
                        model.onOpen(.clipboard)
                    } label: {
                        Text(tr("Открыть", "Open"))
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(model.accent)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(model.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }
    
    private var plannerTabContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !model.tasks.isEmpty {
                Text(tr("Задачи планера", "Planner tasks"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                
                ForEach(model.tasks.prefix(2)) { task in
                    HStack {
                        Text(task.title)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer()
                        Text(task.due)
                            .font(.system(size: 9, weight: .regular))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
            
            Button {
                model.onOpen(.planner)
            } label: {
                HStack {
                    Spacer()
                    Text(tr("Все задачи", "All tasks"))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                }
                .padding(.vertical, 8)
                .background(model.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }
    
    private var focusTabContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(tr("Фокус-сессия", "Focus session"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Button {
                    model.onToggleFocus()
                } label: {
                    HStack(spacing: 4) {
                        if model.focusRunning {
                            Image(systemName: "pause.fill")
                                .font(.system(size: 9, weight: .semibold))
                        } else {
                            Image(systemName: "play.fill")
                                .font(.system(size: 9, weight: .semibold))
                        }
                        Text(model.focusRunning ? tr("Пауза", "Pause") : tr("Старт", "Start"))
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(model.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            
            if model.focusRunning {
                HStack {
                    Spacer()
                    Text(formatTime(model.focusRemainingSeconds))
                        .font(.system(size: 16, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white)
                    Spacer()
                }
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            
            if !model.focusTaskTitle.isEmpty {
                Text(model.focusTaskTitle)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 10)
            }
        }
    }
    
    private var notesTabContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(tr("Быстрая заметка", "Quick note"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Button {
                    model.onOpen(.notes)
                } label: {
                    Text(tr("Все заметки", "All notes"))
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(model.accent)
                }
                .buttonStyle(.plain)
            }
            
            if model.isEditingText {
                TextField("", text: $noteText, prompt: Text(tr("Введите заметку...", "Enter note...")))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .textFieldStyle(.plain)
                    .focused($noteFocused)
                    .onSubmit {
                        if let error = model.onSaveNote(noteText) {
                            noteError = error
                        } else {
                            noteSaved = true
                            noteText = ""
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                noteSaved = false
                            }
                        }
                    }
            } else {
                Button {
                    model.isEditingText = true
                    noteFocused = true
                } label: {
                    HStack {
                        Image(systemName: "plus")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.6))
                        Text(tr("Добавить заметку", "Add note"))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            
            if noteError != nil {
                Text(noteError ?? "")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.red)
                    .padding(.horizontal, 10)
            }
            
            if noteSaved {
                HStack {
                    Spacer()
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.green)
                    Spacer()
                }
                .padding(.vertical, 4)
            }
        }
    }
    
    private var workTabContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("Рабочие материалы", "Work materials"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.8))
            
            HStack {
                Image(systemName: "folder.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                Text(tr("Проекты", "Projects"))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            
            HStack {
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                Text(tr("Документы", "Documents"))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }
    
    private var clipboardTabContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(tr("История буфера", "Clipboard history"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Button {
                    model.onOpen(.clipboard)
                } label: {
                    Text(tr("Открыть", "Open"))
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(model.accent)
                }
                .buttonStyle(.plain)
            }
            
            if model.modules.clipboardActive {
                HStack {
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(model.accent)
                    Text(tr("Запись включена", "Recording is on"))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(model.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                HStack {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                    Text(tr("Запись выключена", "Recording is off"))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }
    
    private func formatTime(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let remainingSeconds = seconds % 60
        return String(format: "%02d:%02d", minutes, remainingSeconds)
    }
    
    private var settingsTabContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                Text(tr("Настройки приложения", "App settings"))
                    .font(.system(size: 10, weight: .medium))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            
            HStack {
                Image(systemName: "moon.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                Text(tr("Тёмная тема", "Dark mode"))
                    .font(.system(size: 10, weight: .medium))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            
            if model.accessibilityNeeded {
                HStack {
                    Image(systemName: "hand.tap.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(model.accent)
                    Text(tr("Требуется доступность", "Accessibility needed"))
                        .font(.system(size: 10, weight: .medium))
                    Spacer()
                    Button {
                        model.onRequestAccessibility()
                    } label: {
                        Text(tr("Включить", "Enable"))
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(model.accent, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(model.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(dateText)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
            Text(clockText)
                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                .foregroundStyle(.white)
            Spacer(minLength: 6)
            iconButton("pin\(model.isPinned ? ".fill" : "")", help: tr("Закрепить", "Pin"), active: model.isPinned) {
                model.isPinned.toggle()
            }
            iconButton("xmark", help: tr("Закрыть", "Close"), active: false) {
                model.onCollapse()
            }
        }
    }

    private func iconButton(_ systemName: String, help: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(active ? model.accent : Color.white.opacity(0.6))
                .frame(width: 22, height: 22)
                .background(Color.white.opacity(0.07), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }

    private var focusRow: some View {
        HStack(spacing: 12) {
            Button {
                model.onToggleFocus()
            } label: {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.13), lineWidth: 3)
                    Circle()
                        .trim(from: 0, to: max(focusProgress, 0.02))
                        .stroke(model.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : .linear(duration: 0.25), value: focusProgress)
                    Image(systemName: model.focusRunning ? "pause.fill" : "play.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 34, height: 34)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(model.focusRunning ? tr("Пауза", "Pause") : tr("Старт", "Start"))
            .accessibilityLabel(model.focusRunning ? tr("Пауза", "Pause") : tr("Старт", "Start"))

            VStack(alignment: .leading, spacing: 2) {
                Text(model.focusPhaseTitle.isEmpty ? tr("Фокус", "Focus") : model.focusPhaseTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                Text(model.focusTaskTitle.isEmpty ? tr("Без задачи", "No task selected") : model.focusTaskTitle)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            Text(focusTimeText)
                .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.06), lineWidth: 0.75)
        )
    }

    private var tasksSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(tr("СКОРО", "UPCOMING"))
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(.white.opacity(0.42))
                Spacer(minLength: 0)
                Button {
                    model.onOpen(.planner)
                } label: {
                    Text(tr("Все задачи", "All tasks"))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(model.accent)
                }
                .buttonStyle(.plain)
            }
            if model.tasks.isEmpty {
                Text(tr("Нет задач с близким сроком", "No upcoming tasks"))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.45))
                    .padding(.vertical, 4)
            } else {
                VStack(spacing: 3) {
                    ForEach(model.tasks.prefix(3)) { task in
                        Button {
                            model.onOpen(.planner)
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(model.accent.opacity(0.85))
                                    .frame(width: 5, height: 5)
                                Text(task.title)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.92))
                                    .lineLimit(1)
                                Text(task.course)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.45))
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text(task.due)
                                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(model.accent.opacity(0.95))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var noteRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "square.and.pencil")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.5))
            TextField(tr("Быстрая заметка…", "Quick note…"), text: $noteText)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(.white)
                .focused($noteFocused)
                .onSubmit { saveNote() }
                .accessibilityLabel(tr("Быстрая заметка", "Quick note"))
            if let noteError {
                Text(noteError)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.red)
                    .lineLimit(1)
                    .transition(.opacity)
            } else if noteSaved {
                Text(tr("Сохранено", "Saved"))
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.green)
                    .transition(.opacity)
            } else {
                Button {
                    saveNote()
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.white.opacity(0.25) : model.accent)
                }
                .buttonStyle(.plain)
                .disabled(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel(tr("Сохранить заметку", "Save note"))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: noteSaved)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: noteError)
    }

    private func saveNote() {
        let trimmed = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let error = model.onSaveNote(trimmed) {
            noteError = error
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                Task { @MainActor in
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                        if noteError == error { noteError = nil }
                    }
                }
            }
            return
        }
        noteError = nil
        noteText = ""
        noteSaved = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            Task { @MainActor in
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                    noteSaved = false
                }
            }
        }
    }

    private var accessibilityNotice: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.orange)
            Text(tr("Свайп неактивен: нужен «Универсальный доступ»", "Swipe is off: Accessibility access is needed"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.72))
                .lineLimit(1)
            Spacer(minLength: 4)
            Button(tr("Разрешить", "Grant")) {
                model.onRequestAccessibility()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(model.accent)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private var actionsRow: some View {
        HStack(spacing: 4) {
            if model.modules.focus {
                actionButton(.focus, icon: "timer", title: tr("Фокус", "Focus"))
            }
            if model.modules.planner {
                actionButton(.planner, icon: "checklist", title: tr("Планер", "Planner"))
            }
            if model.modules.notes {
                actionButton(.notes, icon: "note.text", title: tr("Заметки", "Notes"))
            }
            if model.modules.work {
                actionButton(.work, icon: "briefcase.fill", title: tr("Работа", "Work"))
            }
            if model.modules.clipboard {
                clipboardActionButton
            }
            Spacer(minLength: 0)
            actionButton(.settings, icon: "gearshape.fill", title: tr("Настройки", "Settings"))
        }
    }

    private var clipboardActionButton: some View {
        let title = tr("Буфер", "Clipboard")
        let active = model.modules.clipboardActive
        return Button {
            model.onOpen(.clipboard)
        } label: {
            HStack(spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: active ? "doc.on.clipboard.fill" : "doc.on.clipboard")
                        .font(.system(size: 9.5, weight: .semibold))
                    if active {
                        Circle()
                            .fill(model.accent)
                            .frame(width: 4.5, height: 4.5)
                            .offset(x: 3, y: -2)
                    }
                }
                Text(title)
                    .font(.system(size: 10.5, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(active ? Color.white : Color.white.opacity(0.82))
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .background(
                (active ? model.accent.opacity(0.22) : Color.white.opacity(0.075)),
                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(active
              ? tr("Буфер обмена включён — открыть", "Clipboard history is on — open")
              : tr("Открыть буфер обмена", "Open clipboard"))
        .accessibilityLabel(title)
    }

    private func actionButton(_ destination: NotchDestination, icon: String, title: String) -> some View {
        Button {
            model.onOpen(destination)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 9.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 10.5, weight: .semibold))
            }
            .foregroundStyle(.white.opacity(0.82))
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
    }
}
#endif
