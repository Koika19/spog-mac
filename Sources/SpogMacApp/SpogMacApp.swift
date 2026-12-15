import Foundation
import SwiftUI
import SpogMacCore

@main
struct SpogMacApp: App {
    @State private var planner: SemesterPlanner
    @State private var course = ""
    @State private var title = ""
    @State private var kind: AssessmentKind = .exam
    @State private var dueDate = Date()
    @State private var statusMessage: String?

    private let storageURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let url = appSupport.appendingPathComponent("SpogMac/planner.json")
        self.storageURL = url
        let loaded = SemesterPlannerStore.loadResult(from: url)
        _planner = State(initialValue: loaded.planner)
        _statusMessage = State(initialValue: loaded.warning)
    }

    var body: some Scene {
        WindowGroup("Spog Mac — Планер семестра") {
            VStack(alignment: .leading, spacing: 12) {
                Text(planner.semesterName)
                    .font(.title2.bold())

                if let statusMessage {
                    Text(statusMessage)
                        .font(.callout)
                        .foregroundStyle(.red)
                }

                HStack {
                    TextField("Предмет", text: $course)
                    TextField("Задание (экзамен, зачёт, курсовая)", text: $title)
                    Picker("Тип", selection: $kind) {
                        ForEach(AssessmentKind.allCases, id: \.self) { item in
                            Text(item.displayTitle).tag(item)
                        }
                    }
                    .frame(width: 130)
                    DatePicker("", selection: $dueDate, displayedComponents: .date)
                        .labelsHidden()
                    Button("Добавить") {
                        addTask()
                    }
                }

                Text("Важное на ближайшие 7 дней")
                    .font(.headline)

                List(planner.priorityTasks(from: Date())) { task in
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
                    }
                }
            }
            .padding()
            .frame(minWidth: 720, minHeight: 420)
        }
    }

    private func addTask() {
        let task = StudyTask(course: course, title: title, kind: kind, dueDate: dueDate)
        do {
            try planner.addTaskValidated(task)
            statusMessage = nil
            title = ""
            savePlanner()
        } catch AddTaskError.emptyCourse {
            statusMessage = "Укажите название предмета."
        } catch AddTaskError.emptyTitle {
            statusMessage = "Укажите название задания."
        } catch AddTaskError.duplicate {
            statusMessage = "Такое задание уже есть в списке."
        } catch {
            statusMessage = "Не удалось добавить задание: \(error.localizedDescription)"
        }
    }

    private func savePlanner() {
        do {
            try SemesterPlannerStore.save(planner, to: storageURL)
        } catch {
            statusMessage = "Не удалось сохранить расписание: \(error.localizedDescription)"
        }
    }
}
