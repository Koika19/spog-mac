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

    private let storageURL: URL

    private var listAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.2)
    }

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let url = appSupport.appendingPathComponent("SpogMac/planner.json")
        self.storageURL = url
        let loaded = SemesterPlannerStore.loadResult(from: url)
        _planner = State(initialValue: loaded.planner)
        _statusMessage = State(initialValue: loaded.warning)
        _isError = State(initialValue: loaded.warning != nil)
        self.canSaveToStorage = loaded.canOverwriteStorage
    }

    private var visibleTasks: [StudyTask] {
        showAllTasks ? planner.tasks.sorted { $0.dueDate < $1.dueDate } : planner.priorityTasks(from: Date())
    }

    var body: some Scene {
        WindowGroup("Spog Mac — Планер семестра / Semester Planner") {
            VStack(alignment: .leading, spacing: 12) {
                Text(planner.semesterName)
                    .font(.title2.bold())

                if let statusMessage {
                    Text(statusMessage)
                        .font(.callout)
                        .foregroundStyle(isError ? .red : .secondary)
                }

                HStack {
                    TextField("Предмет / Course", text: $course)
                    TextField("Задание / Task", text: $title)
                    Picker("Тип / Type", selection: $kind) {
                        ForEach(AssessmentKind.allCases, id: \.self) { item in
                            Text(item.displayTitle).tag(item)
                        }
                    }
                    .frame(width: 130)
                    DatePicker("", selection: $dueDate, displayedComponents: .date)
                        .labelsHidden()
                    Button("Добавить / Add") {
                        addTask()
                    }
                    .disabled(!canSaveToStorage)
                }

                HStack {
                    Text(showAllTasks ? "Все задания / All tasks" : "Ближайшие 7 дней / Next 7 days")
                        .font(.headline)
                    Spacer()
                    Toggle("Показать все / Show all", isOn: $showAllTasks)
                }

                List(visibleTasks) { task in
                    HStack {
                        VStack(alignment: .leading) {
                            Text("\(task.course) — \(task.title) (\(task.kind.displayTitle))")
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
                                Text(status.displayTitle).tag(status)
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
    }

    private func addTask() {
        let task = StudyTask(course: course, title: title, kind: kind, dueDate: dueDate)
        do {
            try planner.addTaskValidated(task)
            withAnimation(listAnimation) {
                isError = false
                statusMessage = "Добавлено / Added: \(task.course) — \(task.title)"
                title = ""
                savePlanner()
            }
        } catch AddTaskError.emptyCourse {
            isError = true
            statusMessage = "Укажите название предмета / Enter a course name."
        } catch AddTaskError.emptyTitle {
            isError = true
            statusMessage = "Укажите название задания / Enter a task title."
        } catch AddTaskError.duplicate {
            isError = true
            statusMessage = "Такое задание уже есть / Duplicate task."
        } catch {
            isError = true
            statusMessage = "Ошибка / Error: \(error.localizedDescription)"
        }
    }

    private func savePlanner() {
        guard canSaveToStorage else {
            isError = true
            statusMessage = "Запись заблокирована: сначала восстановите исходный файл / Saving blocked: recover the original file first."
            return
        }
        do {
            try SemesterPlannerStore.save(planner, to: storageURL)
        } catch {
            isError = true
            statusMessage = "Не удалось сохранить / Save failed: \(error.localizedDescription)"
        }
    }
}
#else
@main
struct SpogMacAppStub {
    static func main() {}
}
#endif
