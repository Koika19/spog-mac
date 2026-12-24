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

    var onToggleFocus: () -> Void = {}
    var onOpen: (NotchDestination) -> Void = { _ in }
    var onSaveNote: (String) -> String? = { _ in nil }
    var onCollapse: () -> Void = {}
}

private final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Owns the floating notch-style panel and global trigger monitoring.
@MainActor
final class NotchController: ObservableObject {
    let model = NotchModel()
    @Published private(set) var accessibilityTrusted = AXIsProcessTrusted()

    private var settings = NotchSettings()
    private var panel: NotchPanel?
    private var hostView: NSHostingView<NotchIslandView>?
    private var pollTimer: Timer?
    private var expandWorkItem: DispatchWorkItem?
    private var hideWorkItem: DispatchWorkItem?
    private var isStarted = false

    // Global event tap for the experimental trackpad trigger.
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var swipeAccum: CGFloat = 0
    private var swipeStart = Date.distantPast
    private var swipeActive = false

    init() {
        model.onCollapse = { [weak self] in
            self?.collapse()
        }
    }

    deinit {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }
    }

    func configure(
        language: AppLanguage,
        accent: Color,
        onToggleFocus: @escaping () -> Void,
        onOpen: @escaping (NotchDestination) -> Void,
        onSaveNote: @escaping (String) -> String?
    ) {
        model.language = language
        model.accent = accent
        model.onToggleFocus = onToggleFocus
        model.onOpen = onOpen
        model.onSaveNote = onSaveNote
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
        now: Date
    ) {
        if model.language != language { model.language = language }
        if model.accent != accent { model.accent = accent }
        if model.focusRunning != focusRunning { model.focusRunning = focusRunning }
        if model.focusRemainingSeconds != focusRemainingSeconds { model.focusRemainingSeconds = focusRemainingSeconds }
        if model.focusTotalSeconds != focusTotalSeconds { model.focusTotalSeconds = focusTotalSeconds }
        if model.focusPhaseTitle != focusPhaseTitle { model.focusPhaseTitle = focusPhaseTitle }
        if model.focusTaskTitle != focusTaskTitle { model.focusTaskTitle = focusTaskTitle }
        if model.tasks != tasks { model.tasks = tasks }
        // Refresh the clock once a minute without publishing every second.
        if abs(model.now.timeIntervalSince(now)) > 20 { model.now = now }
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        ensurePanel()
        ensurePollTimer()
        refreshAccessibility()
        syncEventTap()
    }

    func setSettings(_ newSettings: NotchSettings) {
        settings = newSettings
        if !newSettings.isEnabled {
            cancelExpand()
            cancelHide()
            if model.isExpanded { collapse(animated: false) }
        } else if newSettings.hasHoverTrigger {
            ensurePollTimer()
        }
        syncEventTap()
    }

    func refreshAccessibility() {
        let trusted = AXIsProcessTrusted()
        if accessibilityTrusted != trusted { accessibilityTrusted = trusted }
        if settings.isEnabled && settings.isTriggerEnabled(.fourFingerSwipe) {
            let needed = !trusted || eventTap == nil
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

    func expandOnCurrentScreen() {
        expand(on: currentScreen())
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
        panel.hasShadow = true
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.ignoresMouseEvents = true
        panel.alphaValue = 0

        let host = NSHostingView(rootView: NotchIslandView(model: model))
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        self.hostView = host
        self.panel = panel
    }

    func expand(on screen: NSScreen? = nil) {
        guard settings.isEnabled else { return }
        ensurePanel()
        guard let panel, let target = screen ?? currentScreen() ?? NSScreen.screens.first else { return }
        cancelExpand()
        cancelHide()
        if model.isExpanded {
            panel.orderFrontRegardless()
            return
        }
        let collapsed = NotchGeometry.panelRect(in: target.frame, expanded: false)
        let expanded = NotchGeometry.panelRect(in: target.frame, expanded: true)
        panel.setFrame(collapsed, display: false)
        panel.alphaValue = 0
        panel.ignoresMouseEvents = false
        panel.orderFrontRegardless()
        model.isExpanded = true

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if reduceMotion {
            panel.setFrame(expanded, display: true)
            panel.alphaValue = 1
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.24
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(expanded, display: true)
            panel.animator().alphaValue = 1
        }
    }

    func collapse(animated: Bool = true) {
        cancelExpand()
        cancelHide()
        guard let panel else { return }
        guard model.isExpanded || panel.isVisible else { return }
        model.isExpanded = false
        model.isPinned = false

        let targetScreen = panel.screen ?? currentScreen()
        let collapsed = targetScreen.map { NotchGeometry.panelRect(in: $0.frame, expanded: false) }
            ?? panel.frame
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !animated || reduceMotion {
            panel.alphaValue = 0
            panel.ignoresMouseEvents = true
            panel.orderOut(nil)
            return
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.18
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(collapsed, display: true)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self, weak panel] in
            Task { @MainActor in
                guard let self, let panel else { return }
                if !self.model.isExpanded {
                    panel.orderOut(nil)
                    panel.ignoresMouseEvents = true
                }
            }
        })
    }

    // MARK: - Pointer triggers

    private func ensurePollTimer() {
        guard pollTimer == nil else { return }
        let timer = Timer(timeInterval: 0.06, repeats: true) { [weak self] _ in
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
        if model.isExpanded {
            if model.isPinned { cancelHide(); return }
            if let panel, panel.isVisible {
                let insidePanel = panel.frame.insetBy(dx: -6, dy: -6).contains(point)
                if insidePanel || panel.isKeyWindow {
                    cancelHide()
                    return
                }
            }
            if let screen = screen(containing: point),
               NotchGeometry.isHovered(point: point, in: screen.frame, triggers: settings.triggers) {
                cancelHide()
                return
            }
            scheduleHide()
        } else {
            guard settings.hasHoverTrigger else { return }
            if let screen = screen(containing: point),
               NotchGeometry.isHovered(point: point, in: screen.frame, triggers: settings.triggers) {
                scheduleExpand(on: screen)
            } else {
                cancelExpand()
            }
        }
        // Keep Accessibility status fresh while the gesture trigger is enabled.
        if settings.isTriggerEnabled(.fourFingerSwipe) {
            let trusted = AXIsProcessTrusted()
            if trustAccessibilityChanged(trusted) {
                refreshAccessibility()
                syncEventTap()
            }
        }
    }

    private func trustAccessibilityChanged(_ trusted: Bool) -> Bool {
        trusted != accessibilityTrusted
    }

    private func scheduleExpand(on screen: NSScreen) {
        guard expandWorkItem == nil else { return }
        let work = DispatchWorkItem { [weak self, weak screen] in
            Task { @MainActor in
                guard let self, self.settings.isEnabled, !self.model.isExpanded else { return }
                self.expandWorkItem = nil
                guard let screen else { return }
                self.expand(on: screen)
            }
        }
        expandWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14, execute: work)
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
                guard self.model.isExpanded, !self.model.isPinned else { return }
                if let panel = self.panel, panel.isKeyWindow || panel.frame.insetBy(dx: -6, dy: -6).contains(NSEvent.mouseLocation) {
                    return
                }
                self.collapse()
            }
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.62, execute: work)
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
        } else if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            if let runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            }
            self.eventTap = nil
            self.runLoopSource = nil
        }
    }

    private func installEventTapIfNeeded() {
        guard eventTap == nil else { return }
        let mask = (1 << CGEventType.scrollWheel.rawValue) as CGEventMask
        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: NotchController.eventTapCallback,
            userInfo: userInfo
        ) else {
            model.accessibilityNeeded = true
            return
        }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        eventTap = tap
        runLoopSource = source
    }

    private nonisolated static let eventTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard type == .scrollWheel, let userInfo else {
            return Unmanaged.passUnretained(event)
        }
        let controller = Unmanaged<NotchController>.fromOpaque(userInfo).takeUnretainedValue()
        let copy = Unmanaged.passRetained(event)
        DispatchQueue.main.async {
            controller.handleScrollEvent(copy.takeRetainedValue())
        }
        return Unmanaged.passUnretained(event)
    }

    fileprivate func handleScrollEvent(_ event: CGEvent) {
        guard settings.isEnabled, settings.isTriggerEnabled(.fourFingerSwipe), !model.isExpanded else { return }
        // Ignore inertial (momentum) scrolling and classic mouse wheels.
        guard event.getIntegerValueField(.scrollWheelEventMomentumPhase) == 0 else { return }
        guard event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0 else { return }
        let phase = event.getIntegerValueField(.scrollWheelEventScrollPhase)
        let delta = CGFloat(event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1))
        let now = Date()
        if phase == 1 { // began
            swipeAccum = 0
            swipeStart = now
            swipeActive = true
        }
        guard swipeActive else { return }
        if now.timeIntervalSince(swipeStart) > 0.4 {
            swipeAccum = 0
            swipeStart = now
        }
        swipeAccum += delta
        if abs(swipeAccum) >= 110 {
            swipeActive = false
            swipeAccum = 0
            expandOnCurrentScreen()
            return
        }
        if phase == 4 || phase == 8 { // ended / cancelled
            swipeActive = false
            swipeAccum = 0
        }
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
    @State private var hoveringAction: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func tr(_ ru: String, _ en: String) -> String {
        model.language == .ru ? ru : en
    }

    private var clockText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: model.now)
    }

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: model.language == .ru ? "ru_RU" : "en_US")
        formatter.setLocalizedDateFormatFromTemplate("EEE d MMM")
        return formatter.string(from: model.now)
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
        VStack(alignment: .leading, spacing: 11) {
            header
            focusRow
            tasksSection
            noteRow
            actionsRow
        }
        .padding(.horizontal, 18)
        .padding(.top, 11)
        .padding(.bottom, 15)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            NotchIslandShape(bottomRadius: 26)
                .fill(Color(red: 0.045, green: 0.05, blue: 0.065).opacity(0.965))
        }
        .overlay {
            NotchIslandShape(bottomRadius: 26)
                .stroke(Color.white.opacity(0.11), lineWidth: 0.75)
        }
        .clipShape(NotchIslandShape(bottomRadius: 26))
        .environment(\.colorScheme, .dark)
        .tint(model.accent)
        .scaleEffect(model.isExpanded || reduceMotion ? 1 : 0.95, anchor: .top)
        .opacity(model.isExpanded ? 1 : 0)
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.86), value: model.isExpanded)
    }

    private var header: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(model.accent.opacity(0.22))
                    .frame(width: 20, height: 20)
                Circle()
                    .fill(model.accent)
                    .frame(width: 7, height: 7)
                    .shadow(color: model.accent.opacity(0.8), radius: 4)
            }
            Text("SPOG")
                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                .tracking(1.4)
                .foregroundStyle(.white.opacity(0.75))
            Spacer(minLength: 6)
            Text(dateText)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
            Text(clockText)
                .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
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
                .onSubmit { saveNote() }
            if noteSaved {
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
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: noteSaved)
    }

    private func saveNote() {
        let trimmed = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if model.onSaveNote(trimmed) == nil {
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
    }

    private var actionsRow: some View {
        HStack(spacing: 6) {
            actionButton(.focus, icon: "timer", title: tr("Фокус", "Focus"))
            actionButton(.planner, icon: "checklist", title: tr("Планер", "Planner"))
            actionButton(.notes, icon: "note.text", title: tr("Заметки", "Notes"))
            actionButton(.work, icon: "briefcase.fill", title: tr("Работа", "Work"))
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
    }
}
#endif
