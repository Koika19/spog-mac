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

    private let storageURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let url = appSupport.appendingPathComponent("SpogMac/planner.json")
        self.storageURL = url
        _planner = State(initialValue: SemesterPlannerStore.load(from: url))
    }

    var body: some Scene {
        WindowGroup("Spog Mac — Планер семестра") {
            VStack(alignment: .leading, spacing: 12) {
                Text(planner.semesterName)
                    .font(.title2.bold())

                HStack {
                    TextField("Предмет", text: $course)
                    TextField("Задание (экзамен, зачёт, курсовая)", text: $title)
                    Picker("Тип", selection: $kind) {
                        ForEach(AssessmentKind.allCases, id: \.self) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .frame(width: 130)
                    DatePicker("", selection: $dueDate, displayedComponents: .date)
                        .labelsHidden()
                    Button("Добавить") {
                        let task = StudyTask(course: course, title: title, kind: kind, dueDate: dueDate)
                        if planner.addTask(task) {
                            try? SemesterPlannerStore.save(planner, to: storageURL)
                            title = ""
                        }
                    }
                }

                Text("Важное на ближайшие 7 дней")
                    .font(.headline)

                List(planner.priorityTasks(from: Date())) { task in
                    HStack {
                        VStack(alignment: .leading) {
                            Text("\(task.course) — \(task.title) (\(task.kind.rawValue))")
                            Text(task.dueDate, style: .date)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker("", selection: Binding(
                            get: { task.status },
                            set: { newStatus in
                                planner.setStatus(taskID: task.id, status: newStatus)
                                try? SemesterPlannerStore.save(planner, to: storageURL)
                            }
                        )) {
                            ForEach(TaskStatus.allCases, id: \.self) { status in
                                Text(status.rawValue).tag(status)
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
}
