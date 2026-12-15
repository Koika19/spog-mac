import Foundation

public enum AssessmentKind: String, Codable, CaseIterable {
    case exam
    case test
    case coursework
}

public enum TaskStatus: String, Codable, CaseIterable {
    case pending
    case inProgress
    case done
}

public struct StudyTask: Identifiable, Codable, Equatable {
    public let id: UUID
    public let course: String
    public let title: String
    public let kind: AssessmentKind
    public let dueDate: Date
    public var status: TaskStatus

    public init(
        id: UUID = UUID(),
        course: String,
        title: String,
        kind: AssessmentKind,
        dueDate: Date,
        status: TaskStatus = .pending
    ) {
        self.id = id
        self.course = course
        self.title = title
        self.kind = kind
        self.dueDate = dueDate
        self.status = status
    }
}

public struct SemesterPlanner {
    public let semesterName: String
    public private(set) var courses: [String]
    public private(set) var tasks: [StudyTask]

    public init(semesterName: String, courses: [String] = [], tasks: [StudyTask] = []) {
        self.semesterName = semesterName
        self.courses = courses
        self.tasks = tasks
    }

    public mutating func addCourse(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !courses.contains(trimmed) else { return }
        courses.append(trimmed)
    }

    public mutating func addTask(_ task: StudyTask) {
        addCourse(task.course)
        tasks.append(task)
    }

    public mutating func markDone(taskID: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        tasks[index].status = .done
    }

    public func priorityTasks(from referenceDate: Date, daysAhead: Int = 7, calendar: Calendar = .current) -> [StudyTask] {
        let startOfDay = calendar.startOfDay(for: referenceDate)
        guard let endDate = calendar.date(byAdding: .day, value: daysAhead, to: startOfDay) else {
            return []
        }
        return tasks
            .filter { $0.status != .done && $0.dueDate >= startOfDay && $0.dueDate <= endDate }
            .sorted { $0.dueDate < $1.dueDate }
    }
}
