import Foundation
#if canImport(SwiftUI)
import SwiftUI
import AppKit
import Combine
import ApplicationServices
import SpogMacCore

enum NotchDestination {
    case home
    case planner
    case focus
    case notes
    case work
    case settings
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

    var onToggleFocus: () -> Void = {}
    var onOpen: (NotchDestination) -> Void = { _ in }
    var onSaveNote: (String) -> String? = { _ in nil }
    var onRequestAccessibility: () -> Void = {}
    var onCollapse: () -> Void = {}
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
    private var collapseWorkItem: DispatchWorkItem?
    private var resignKeyObserver: NSObjectProtocol?
    private var isStarted = false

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
        collapseWorkItem?.cancel()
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
        onRequestAccessibility: @escaping () -> Void
    ) {
        model.language = language
        model.accent = accent
        model.onToggleFocus = onToggleFocus
        model.onOpen = onOpen
        model.onSaveNote = onSaveNote
        model.onRequestAccessibility = onRequestAccessibility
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

    private func ensurePanel() {
        guard panel == nil else { return }
        let panel = NotchPanel(
            contentRect: CGRect(x: 0, y: 0, width: NotchGeometry.maxExpandedWidth, height: NotchGeometry.expandedHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.ignoresMouseEvents = true
        panel.alphaValue = 0
        panel.onCancel = { [weak self] in
            self?.collapse()
        }

        let host = NSHostingView(rootView: NotchIslandView(model: model))
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        self.hostView = host
        self.panel = panel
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

    private func cancelCollapse() {
        collapseWorkItem?.cancel()
        collapseWorkItem = nil
    }

    /// - Parameter sticky: opens the island pinned. Used for remote triggers
    ///   (corners, swipe, menu) where the pointer starts far from the top panel.
    ///   The panel keeps its full expanded window frame while visible and the
    ///   SwiftUI backdrop morphs from the notch pill to the island. This avoids
    ///   AppKit window-frame animation fighting the SwiftUI spring layout.
    func expand(on screen: NSScreen? = nil, sticky: Bool = false) {
        guard settings.isEnabled else { return }
        ensurePanel()
        guard let panel, let target = screen ?? currentScreen() ?? NSScreen.screens.first else { return }
        cancelExpand()
        cancelHide()
        cancelCollapse()
        if model.isExpanded {
            if sticky { model.isPinned = true }
            panel.orderFrontRegardless()
            return
        }
        let expanded = NotchGeometry.panelRect(in: target.frame, expanded: true)
        panel.setFrame(expanded, display: false)
        panel.alphaValue = 1
        panel.ignoresMouseEvents = false
        panel.orderFrontRegardless()
        // Let the collapsed notch backdrop lay out before animating open.
        hostView?.layoutSubtreeIfNeeded()
        model.isPinned = sticky
        // The view was already rendered in its collapsed pill state, so this
        // drives the SwiftUI spring directly (respecting Reduce Motion there).
        model.isExpanded = true
    }

    func collapse(animated: Bool = true) {
        cancelExpand()
        cancelHide()
        cancelCollapse()
        guard let panel else { return }
        guard model.isExpanded || panel.isVisible else { return }
        model.isExpanded = false
        model.isPinned = false
        model.isEditingText = false
        panel.ignoresMouseEvents = true

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !animated || reduceMotion {
            panel.alphaValue = 0
            panel.orderOut(nil)
            return
        }
        // Keep the window visible while SwiftUI shrinks the backdrop back into
        // the notch pill, then hide it so it stops intercepting clicks.
        let work = DispatchWorkItem { [weak self, weak panel] in
            Task { @MainActor in
                guard let self, let panel else { return }
                self.collapseWorkItem = nil
                guard !self.model.isExpanded else { return }
                panel.alphaValue = 0
                panel.ignoresMouseEvents = true
                panel.orderOut(nil)
            }
        }
        collapseWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34, execute: work)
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
                guard let self, self.settings.isEnabled, !self.model.isExpanded else { return }
                self.expandWorkItem = nil
                guard let screen else { return }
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

    var body: some View {
        GeometryReader { proxy in
            let expanded = model.isExpanded
            ZStack(alignment: .top) {
                // Native notch-like backdrop: near-black, flush with the top
                // edge, square top corners and rounded bottom corners. It morphs
                // from a small notch pill to the full island and back.
                NotchIslandShape(bottomRadius: expanded ? 26 : 15)
                    .fill(Color(red: 0.025, green: 0.027, blue: 0.033).opacity(expanded ? 0.99 : 0.96))
                    .overlay {
                        NotchIslandShape(bottomRadius: expanded ? 26 : 15)
                            .stroke(Color.white.opacity(expanded ? 0.06 : 0), lineWidth: 0.6)
                    }
                    .frame(
                        width: expanded ? proxy.size.width : min(220, proxy.size.width),
                        height: expanded ? proxy.size.height : NotchGeometry.collapsedHeight
                    )
                    .frame(maxWidth: .infinity, alignment: .center)

                VStack(alignment: .leading, spacing: 11) {
                    header
                    if model.modules.focus {
                        focusRow
                    }
                    if model.modules.planner {
                        tasksSection
                    }
                    if model.modules.notes {
                        noteRow
                    }
                    if model.accessibilityNeeded {
                        accessibilityNotice
                    }
                    actionsRow
                }
                .padding(.horizontal, 18)
                .padding(.top, 11)
                .padding(.bottom, 15)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .opacity(expanded ? 1 : 0)
                .scaleEffect(expanded || reduceMotion ? 1 : 0.97, anchor: .top)
                .allowsHitTesting(expanded)
                .accessibilityHidden(!expanded)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.86), value: expanded)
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
        HStack(spacing: 6) {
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
            Spacer(minLength: 0)
            actionButton(.settings, icon: "gearshape.fill", title: tr("Настройки", "Settings"))
        }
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
            .padding(.horizontal, 8)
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
