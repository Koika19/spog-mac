import Foundation
#if canImport(SwiftUI)
import SwiftUI
import SpogMacCore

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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let canSaveToStorage: Bool
    private let language: AppLanguage
    private let strings: PlannerStrings

    private let storageURL: URL

    private var listAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.2)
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

    var body: some Scene {
        WindowGroup(strings.windowTitle) {
            VStack(alignment: .leading, spacing: 12) {
                Text(planner.semesterName)
                    .font(.title2.bold())

                if let statusMessage {
                    Text(statusMessage)
                        .font(.callout)
                        .foregroundStyle(isError ? .red : .secondary)
                }

                HStack {
                    TextField(strings.courseField, text: $course)
                    TextField(strings.taskField, text: $title)
                    Picker(strings.typePicker, selection: $kind) {
                        ForEach(AssessmentKind.allCases, id: \.self) { item in
                            Text(item.displayTitle(for: language)).tag(item)
                        }
                    }
                    .frame(width: 130)
                    DatePicker("", selection: $dueDate, displayedComponents: .date)
                        .labelsHidden()
                    Button(strings.addButton) {
                        addTask()
                    }
                    .disabled(!canSaveToStorage)
                }

                HStack {
                    Text(showAllTasks ? strings.allTasksHeading : strings.nextSevenDaysHeading)
                        .font(.headline)
                    Spacer()
                    Toggle(strings.showAllToggle, isOn: $showAllTasks)
                }

                List(visibleTasks) { task in
                    HStack {
                        VStack(alignment: .leading) {
                            Text("\(task.course) — \(task.title) (\(task.kind.displayTitle(for: language)))")
                            Text(task.dueDate, style: .date)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker("", selection: Binding(
                            get: { task.status },
                            set: { newStatus in
                                planner.setStatus(taskID: task.id, status: newStatus)
                                savePlanner()
                            }
                        )) {
                            ForEach(TaskStatus.allCases, id: \.self) { status in
                                Text(status.displayTitle(for: language)).tag(status)
                            }
                        }
                        .frame(width: 150)
                        .disabled(!canSaveToStorage)
                    }
                }
                .animation(listAnimation, value: showAllTasks)
            }
            .padding()
            .frame(minWidth: 760, minHeight: 440)
        }
        .defaultSize(width: 900, height: 520)
        .defaultPosition(.center)
        .windowResizability(.contentMinSize)
    }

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
#else
@main
struct SpogMacAppStub {
    static func main() {}
}
#endif
