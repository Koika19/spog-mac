import Foundation
#if canImport(SwiftUI)
import SwiftUI
import SpogMacCore

// MARK: - Theme

private enum SpogTheme {
    static let backgroundTop = Color(red: 0.075, green: 0.078, blue: 0.098)
    static let backgroundBottom = Color(red: 0.032, green: 0.034, blue: 0.048)
    static let surface = Color.white.opacity(0.045)
    static let surfaceStrong = Color.white.opacity(0.075)
    static let border = Color.white.opacity(0.09)
    static let borderStrong = Color.white.opacity(0.15)
    static let text = Color.white.opacity(0.94)
    static let muted = Color.white.opacity(0.56)
    static let faint = Color.white.opacity(0.34)

    static let violet = Color(red: 0.45, green: 0.42, blue: 1.0)
    static let cyan = Color(red: 0.30, green: 0.74, blue: 1.0)
    static let pink = Color(red: 0.92, green: 0.38, blue: 0.62)
    static let amber = Color(red: 1.0, green: 0.72, blue: 0.34)
    static let green = Color(red: 0.30, green: 0.86, blue: 0.60)

    static let accentGradient = LinearGradient(
        colors: [violet, cyan],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

private extension View {
    func glassCard(cornerRadius: CGFloat = 20) -> some View {
        self
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Color.white.opacity(0.035))
                    )
            }
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(SpogTheme.border, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.18), radius: 18, x: 0, y: 10)
    }
}

// MARK: - App

@main
struct SpogMacApp: App {
    @State private var planner: SemesterPlanner
    @State private var course = ""
    @State private var title = ""
    @State private var kind: AssessmentKind = .exam
    @State private var dueDate = Date()
    @State private var showAllTasks = false
    @State private var statusMessage: String?
    @State private var isError = false
    @State private var editingTask: StudyTask?
    @State private var taskPendingDeletion: StudyTask?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let canSaveToStorage: Bool
    private let language: AppLanguage
    private let strings: PlannerStrings

    private let storageURL: URL

    private var listAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.22)
    }

    init() {
        let language = AppLanguage.current
        let strings = PlannerStrings(language: language)
        self.language = language
        self.strings = strings
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let url = appSupport.appendingPathComponent("SpogMac/planner.json")
        self.storageURL = url
        let loaded = SemesterPlannerStore.loadResult(from: url, locale: Locale.current)
        _planner = State(initialValue: loaded.planner)
        _statusMessage = State(initialValue: loaded.warning)
        _isError = State(initialValue: loaded.warning != nil)
        self.canSaveToStorage = loaded.canOverwriteStorage
    }

    private var visibleTasks: [StudyTask] {
        showAllTasks ? planner.tasks.sorted { $0.dueDate < $1.dueDate } : planner.priorityTasks(from: Date())
    }

    private var doneCount: Int {
        planner.tasks.filter { $0.status == .done }.count
    }

    private var activeCount: Int {
        planner.tasks.filter { $0.status != .done }.count
    }

    private var progress: Double {
        guard !planner.tasks.isEmpty else { return 0 }
        return Double(doneCount) / Double(planner.tasks.count)
    }

    var body: some Scene {
        WindowGroup(strings.windowTitle) {
            ZStack {
                background

                HStack(spacing: 0) {
                    sidebar
                    Divider().overlay(SpogTheme.border)
                    mainContent
                }
            }
            .preferredColorScheme(.dark)
            .frame(minWidth: 900, minHeight: 580)
            .sheet(item: $editingTask) { task in
                EditTaskSheet(
                    task: task,
                    language: language,
                    strings: strings,
                    onSave: { updated in
                        editingTask = nil
                        updateTask(updated)
                    },
                    onCancel: { editingTask = nil }
                )
            }
            .alert(
                strings.deleteConfirmTitle,
                isPresented: Binding(
                    get: { taskPendingDeletion != nil },
                    set: { if !$0 { taskPendingDeletion = nil } }
                ),
                presenting: taskPendingDeletion
            ) { task in
                Button(strings.deleteButton, role: .destructive) {
                    taskPendingDeletion = nil
                    deleteTask(task)
                }
                Button(strings.cancelButton, role: .cancel) {
                    taskPendingDeletion = nil
                }
            } message: { task in
                Text(strings.deleteConfirmMessage(course: task.course, title: task.title))
            }
        }
        .defaultSize(width: 1060, height: 700)
        .defaultPosition(.center)
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
    }

    // MARK: Background

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [SpogTheme.backgroundTop, SpogTheme.backgroundBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(SpogTheme.violet.opacity(0.24))
                .frame(width: 520, height: 520)
                .blur(radius: 150)
                .offset(x: -360, y: -270)

            Circle()
                .fill(SpogTheme.cyan.opacity(0.15))
                .frame(width: 460, height: 460)
                .blur(radius: 150)
                .offset(x: 390, y: -240)

            Circle()
                .fill(SpogTheme.pink.opacity(0.09))
                .frame(width: 400, height: 400)
                .blur(radius: 160)
                .offset(x: 280, y: 340)
        }
        .ignoresSafeArea()
    }

    // MARK: Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(SpogTheme.accentGradient)
                    Image(systemName: "sparkles")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 40, height: 40)
                .shadow(color: SpogTheme.violet.opacity(0.45), radius: 14, y: 6)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Spog")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(SpogTheme.text)
                    Text("Mac")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(SpogTheme.muted)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(strings.overviewSectionTitle.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(SpogTheme.faint)

                HStack(spacing: 10) {
                    Image(systemName: "books.vertical.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(SpogTheme.cyan)
                    Text(planner.semesterName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(SpogTheme.text)
                        .lineLimit(2)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(cornerRadius: 14)
            }

            VStack(spacing: 8) {
                SidebarNavButton(
                    title: strings.nextSevenDaysHeading,
                    icon: "calendar.badge.clock",
                    count: planner.priorityTasks(from: Date()).count,
                    isSelected: !showAllTasks
                ) {
                    withAnimation(listAnimation) { showAllTasks = false }
                }

                SidebarNavButton(
                    title: strings.allTasksHeading,
                    icon: "tray.full.fill",
                    count: planner.tasks.count,
                    isSelected: showAllTasks
                ) {
                    withAnimation(listAnimation) { showAllTasks = true }
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(strings.progressTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(SpogTheme.muted)
                    Spacer()
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(SpogTheme.text)
                }

                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.08))
                        Capsule()
                            .fill(SpogTheme.accentGradient)
                            .frame(width: max(0, min(1, progress)) * geometry.size.width)
                    }
                }
                .frame(height: 8)

                HStack(spacing: 0) {
                    SidebarStat(value: planner.tasks.count, label: strings.totalStat)
                    Spacer()
                    SidebarStat(value: activeCount, label: strings.activeStat)
                    Spacer()
                    SidebarStat(value: doneCount, label: strings.doneStat)
                }
            }
            .padding(14)
            .glassCard(cornerRadius: 16)

            Text(strings.appTagline)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(SpogTheme.faint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.top, 44)
        .padding(.bottom, 22)
        .frame(width: 246, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.ultraThinMaterial)
    }

    // MARK: Main

    private var mainContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            header

            if let statusMessage {
                StatusBanner(message: statusMessage, isError: isError)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            addTaskCard

            HStack(alignment: .firstTextBaseline) {
                Text(showAllTasks ? strings.allTasksHeading : strings.nextSevenDaysHeading)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(SpogTheme.text)
                Text("\(visibleTasks.count)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(SpogTheme.muted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.07)))
                Spacer()
                if !visibleTasks.isEmpty {
                    Text(showAllTasks ? strings.allTasksHeading : strings.nextSevenDaysHeading)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(SpogTheme.faint)
                }
            }

            taskList
        }
        .padding(.horizontal, 30)
        .padding(.top, 30)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text(planner.semesterName)
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(SpogTheme.text)
                    .lineLimit(1)

                Text(strings.appTagline)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SpogTheme.muted)
            }

            Spacer()

            HStack(spacing: 8) {
                Image(systemName: "calendar")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SpogTheme.cyan)
                Text(Date(), style: .date)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SpogTheme.text)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(SpogTheme.border, lineWidth: 1))
        }
    }

    private var addTaskCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(SpogTheme.cyan)
                Text(strings.addSectionTitle)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(SpogTheme.text)
            }

            HStack(spacing: 12) {
                LabeledField(icon: "book.closed.fill", label: strings.courseField) {
                    TextField(strings.coursePlaceholder, text: $course)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(SpogTheme.text)
                        .onSubmit { addTask() }
                }

                LabeledField(icon: "checklist", label: strings.taskField) {
                    TextField(strings.taskPlaceholder, text: $title)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(SpogTheme.text)
                        .onSubmit { addTask() }
                }
            }

            HStack(spacing: 12) {
                HStack(spacing: 6) {
                    ForEach(AssessmentKind.allCases, id: \.self) { item in
                        KindButton(
                            title: item.displayTitle(for: language),
                            icon: item.iconName,
                            tint: item.tint,
                            isSelected: kind == item
                        ) {
                            kind = item
                        }
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 8) {
                    Image(systemName: "calendar")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(SpogTheme.muted)
                    DatePicker(strings.dueLabel, selection: $dueDate, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.field)
                        .font(.system(size: 12, weight: .medium))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.055)))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(SpogTheme.border, lineWidth: 1))

                Button(action: addTask) {
                    HStack(spacing: 7) {
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 11, weight: .bold))
                        Text(strings.addButton)
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(SpogTheme.accentGradient)
                    )
                    .shadow(color: SpogTheme.violet.opacity(0.35), radius: 12, y: 6)
                }
                .buttonStyle(.plain)
                .disabled(!canSaveToStorage)
                .opacity(canSaveToStorage ? 1 : 0.45)
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 20)
    }

    private var taskList: some View {
        ScrollView {
            if visibleTasks.isEmpty {
                VStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(SpogTheme.violet.opacity(0.16))
                            .frame(width: 74, height: 74)
                        Image(systemName: showAllTasks ? "tray" : "sparkles")
                            .font(.system(size: 27, weight: .semibold))
                            .foregroundStyle(SpogTheme.accentGradient)
                    }

                    Text(showAllTasks ? strings.emptyAllTitle : strings.emptyTitle)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(SpogTheme.text)

                    Text(showAllTasks ? strings.emptyAllSubtitle : strings.emptySubtitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(SpogTheme.muted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 320)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 54)
                .padding(.bottom, 40)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(visibleTasks) { task in
                        TaskRow(
                            task: task,
                            language: language,
                            strings: strings,
                            canEdit: canSaveToStorage,
                            onStatusChange: { newStatus in
                                planner.setStatus(taskID: task.id, status: newStatus)
                                savePlanner()
                            },
                            onEdit: { editingTask = task },
                            onDelete: { taskPendingDeletion = task }
                        )
                    }
                }
                .padding(.bottom, 8)
            }
        }
        .scrollIndicators(.hidden)
        .animation(listAnimation, value: showAllTasks)
    }

    // MARK: Actions

    private func addTask() {
        let task = StudyTask(course: course, title: title, kind: kind, dueDate: dueDate)
        do {
            try planner.addTaskValidated(task)
            withAnimation(listAnimation) {
                isError = false
                statusMessage = strings.addedMessage(course: task.course, title: task.title)
                title = ""
                savePlanner()
            }
        } catch AddTaskError.emptyCourse {
            isError = true
            statusMessage = strings.emptyCourseError
        } catch AddTaskError.emptyTitle {
            isError = true
            statusMessage = strings.emptyTitleError
        } catch AddTaskError.duplicate {
            isError = true
            statusMessage = strings.duplicateError
        } catch {
            isError = true
            statusMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func updateTask(_ task: StudyTask) {
        do {
            try planner.updateTaskValidated(task)
            withAnimation(listAnimation) {
                isError = false
                statusMessage = strings.updatedMessage(course: task.course, title: task.title)
                savePlanner()
            }
        } catch AddTaskError.emptyCourse {
            isError = true
            statusMessage = strings.emptyCourseError
        } catch AddTaskError.emptyTitle {
            isError = true
            statusMessage = strings.emptyTitleError
        } catch AddTaskError.duplicate {
            isError = true
            statusMessage = strings.duplicateError
        } catch AddTaskError.notFound {
            isError = true
            statusMessage = strings.notFoundError
        } catch {
            isError = true
            statusMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func deleteTask(_ task: StudyTask) {
        guard planner.removeTask(taskID: task.id) else {
            isError = true
            statusMessage = strings.notFoundError
            return
        }
        withAnimation(listAnimation) {
            isError = false
            statusMessage = strings.deletedMessage(course: task.course, title: task.title)
            savePlanner()
        }
    }

    private func savePlanner() {
        guard canSaveToStorage else {
            isError = true
            statusMessage = strings.saveBlockedError
            return
        }
        do {
            try SemesterPlannerStore.save(planner, to: storageURL)
        } catch {
            isError = true
            statusMessage = strings.saveFailedError(error.localizedDescription)
        }
    }
}

// MARK: - Components

private struct SidebarNavButton: View {
    let title: String
    let icon: String
    let count: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.white : SpogTheme.muted)
                    .frame(width: 18)

                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? SpogTheme.text : SpogTheme.muted)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Text("\(count)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(isSelected ? SpogTheme.text : SpogTheme.faint)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(isSelected ? 0.12 : 0.05)))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(isSelected ? SpogTheme.violet.opacity(0.18) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(isSelected ? SpogTheme.violet.opacity(0.35) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct SidebarStat: View {
    let value: Int
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value)")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(SpogTheme.text)
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(SpogTheme.faint)
                .lineLimit(1)
        }
    }
}

private struct LabeledField<Content: View>: View {
    let icon: String
    let label: String
    let content: Content

    init(icon: String, label: String, @ViewBuilder content: () -> Content) {
        self.icon = icon
        self.label = label
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(.system(size: 9, weight: .bold))
                .tracking(1.1)
                .foregroundStyle(SpogTheme.faint)

            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SpogTheme.muted)
                content
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.055)))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(SpogTheme.border, lineWidth: 1))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct KindButton: View {
    let title: String
    let icon: String
    let tint: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: isSelected ? .bold : .medium))
            }
            .foregroundStyle(isSelected ? Color.white : SpogTheme.muted)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                Capsule().fill(isSelected ? tint.opacity(0.28) : Color.white.opacity(0.045))
            )
            .overlay(
                Capsule().strokeBorder(isSelected ? tint.opacity(0.55) : SpogTheme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct StatusBanner: View {
    let message: String
    let isError: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: 13, weight: .semibold))
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .foregroundStyle(isError ? Color(red: 1.0, green: 0.55, blue: 0.55) : SpogTheme.green)
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill((isError ? Color.red : SpogTheme.green).opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder((isError ? Color.red : SpogTheme.green).opacity(0.26), lineWidth: 1)
        )
    }
}

private struct TaskRow: View {
    let task: StudyTask
    let language: AppLanguage
    let strings: PlannerStrings
    let canEdit: Bool
    let onStatusChange: (TaskStatus) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(task.kind.tint.opacity(0.16))
                Image(systemName: task.kind.iconName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(task.kind.tint)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Text(task.course)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(SpogTheme.text)
                        .lineLimit(1)
                    Text(task.kind.displayTitle(for: language))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(task.kind.tint)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(task.kind.tint.opacity(0.12)))
                }

                Text(task.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SpogTheme.muted)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Image(systemName: "calendar")
                        .font(.system(size: 10, weight: .semibold))
                    Text(task.dueDate, style: .date)
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(SpogTheme.faint)
            }

            Spacer(minLength: 8)

            Menu {
                ForEach(TaskStatus.allCases, id: \.self) { status in
                    Button {
                        onStatusChange(status)
                    } label: {
                        Label(status.displayTitle(for: language), systemImage: status.iconName)
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: task.status.iconName)
                        .font(.system(size: 10, weight: .semibold))
                    Text(task.status.displayTitle(for: language))
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(task.status.tint)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Capsule().fill(task.status.tint.opacity(0.14)))
                .overlay(Capsule().strokeBorder(task.status.tint.opacity(0.30), lineWidth: 1))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .disabled(!canEdit)
            .opacity(canEdit ? 1 : 0.5)

            HStack(spacing: 2) {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(SpogTheme.muted)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color.white.opacity(0.05)))
                }
                .buttonStyle(.plain)
                .help(strings.editButton)

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color(red: 1.0, green: 0.55, blue: 0.55))
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color.red.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help(strings.deleteButton)
            }
            .disabled(!canEdit)
            .opacity(canEdit ? (isHovering ? 1 : 0) : 0.35)
            .animation(.easeInOut(duration: 0.15), value: isHovering)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(isHovering ? 0.045 : 0.015))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isHovering ? SpogTheme.borderStrong : SpogTheme.border, lineWidth: 1)
        )
        .shadow(color: .black.opacity(isHovering ? 0.16 : 0.06), radius: 14, x: 0, y: 6)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}

private struct EditTaskSheet: View {
    let task: StudyTask
    let language: AppLanguage
    let strings: PlannerStrings
    let onSave: (StudyTask) -> Void
    let onCancel: () -> Void

    @State private var course: String
    @State private var title: String
    @State private var kind: AssessmentKind
    @State private var dueDate: Date

    init(
        task: StudyTask,
        language: AppLanguage,
        strings: PlannerStrings,
        onSave: @escaping (StudyTask) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.task = task
        self.language = language
        self.strings = strings
        self.onSave = onSave
        self.onCancel = onCancel
        _course = State(initialValue: task.course)
        _title = State(initialValue: task.title)
        _kind = State(initialValue: task.kind)
        _dueDate = State(initialValue: task.dueDate)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(task.kind.tint.opacity(0.18))
                    Image(systemName: "pencil")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(task.kind.tint)
                }
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(strings.editButton)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(SpogTheme.text)
                    Text(task.course)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(SpogTheme.muted)
                        .lineLimit(1)
                }
            }

            VStack(spacing: 12) {
                LabeledField(icon: "book.closed.fill", label: strings.courseField) {
                    TextField(strings.coursePlaceholder, text: $course)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(SpogTheme.text)
                }

                LabeledField(icon: "checklist", label: strings.taskField) {
                    TextField(strings.taskPlaceholder, text: $title)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(SpogTheme.text)
                        .onSubmit(save)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(strings.typePicker.uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(SpogTheme.faint)

                HStack(spacing: 6) {
                    ForEach(AssessmentKind.allCases, id: \.self) { item in
                        KindButton(
                            title: item.displayTitle(for: language),
                            icon: item.iconName,
                            tint: item.tint,
                            isSelected: kind == item
                        ) {
                            kind = item
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(strings.dueLabel.uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(SpogTheme.faint)

                HStack(spacing: 8) {
                    Image(systemName: "calendar")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(SpogTheme.muted)
                    DatePicker(strings.dueLabel, selection: $dueDate, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.field)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.055)))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(SpogTheme.border, lineWidth: 1))
            }

            HStack(spacing: 10) {
                Spacer()
                Button(strings.cancelButton, action: onCancel)
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SpogTheme.muted)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.06)))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(SpogTheme.border, lineWidth: 1))

                Button(action: save) {
                    HStack(spacing: 7) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                        Text(strings.saveButton)
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(SpogTheme.accentGradient)
                    )
                    .shadow(color: SpogTheme.violet.opacity(0.35), radius: 12, y: 6)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(22)
        .frame(width: 450)
        .background(
            ZStack {
                LinearGradient(
                    colors: [SpogTheme.backgroundTop, SpogTheme.backgroundBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(SpogTheme.violet.opacity(0.25))
                    .frame(width: 260, height: 260)
                    .blur(radius: 90)
                    .offset(x: -150, y: -150)
            }
        )
        .preferredColorScheme(.dark)
    }

    private func save() {
        onSave(
            StudyTask(
                id: task.id,
                course: course,
                title: title,
                kind: kind,
                dueDate: dueDate,
                status: task.status
            )
        )
    }
}

// MARK: - Model styling

private extension AssessmentKind {
    var iconName: String {
        switch self {
        case .exam: return "graduationcap.fill"
        case .test: return "checkmark.seal.fill"
        case .coursework: return "doc.text.fill"
        }
    }

    var tint: Color {
        switch self {
        case .exam: return SpogTheme.amber
        case .test: return SpogTheme.cyan
        case .coursework: return SpogTheme.violet
        }
    }
}

private extension TaskStatus {
    var iconName: String {
        switch self {
        case .pending: return "clock.fill"
        case .inProgress: return "bolt.fill"
        case .done: return "checkmark.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .pending: return SpogTheme.amber
        case .inProgress: return SpogTheme.cyan
        case .done: return SpogTheme.green
        }
    }
}

#else
@main
struct SpogMacAppStub {
    static func main() {}
}
#endif
