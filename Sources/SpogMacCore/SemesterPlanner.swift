import Foundation

public enum AssessmentKind: String, Codable, CaseIterable {
    case exam = "Экзамен"
    case test = "Зачёт"
    case coursework = "Курсовая"
}

public enum TaskStatus: String, Codable, CaseIterable {
    case pending = "К выполнению"
    case inProgress = "В работе"
    case done = "Готово"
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
        self.course = course.trimmingCharacters(in: .whitespacesAndNewlines)
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.kind = kind
        self.dueDate = dueDate
        self.status = status
    }
}

public struct SemesterPlanner: Codable, Equatable {
    public let semesterName: String
    public private(set) var courses: [String]
    public private(set) var tasks: [StudyTask]

    public init(semesterName: String, courses: [String] = [], tasks: [StudyTask] = []) {
        self.semesterName = semesterName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.courses = courses
        self.tasks = tasks
    }

    public mutating func addCourse(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !courses.contains(trimmed) else { return }
        courses.append(trimmed)
    }

    @discardableResult
    public mutating func addTask(_ task: StudyTask) -> Bool {
        let course = task.course.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !course.isEmpty, !title.isEmpty else { return false }

        let normalized = StudyTask(
            id: task.id,
            course: course,
            title: title,
            kind: task.kind,
            dueDate: task.dueDate,
            status: task.status
        )
        let isDuplicate = tasks.contains {
            $0.course == normalized.course &&
            $0.title == normalized.title &&
            $0.kind == normalized.kind &&
            $0.dueDate == normalized.dueDate
        }
        guard !isDuplicate else { return false }

        addCourse(course)
        tasks.append(normalized)
        return true
    }

    public mutating func setStatus(taskID: UUID, status: TaskStatus) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        tasks[index].status = status
    }

    public mutating func markDone(taskID: UUID) {
        setStatus(taskID: taskID, status: .done)
    }

    public func priorityTasks(from referenceDate: Date, daysAhead: Int = 7, calendar: Calendar = .current) -> [StudyTask] {
        let startOfDay = calendar.startOfDay(for: referenceDate)
        guard let endExclusive = calendar.date(byAdding: .day, value: daysAhead + 1, to: startOfDay) else {
            return []
        }
        return tasks
            .filter { $0.status != .done && $0.dueDate >= startOfDay && $0.dueDate < endExclusive }
            .sorted { $0.dueDate < $1.dueDate }
    }
}

public enum SemesterPlannerStore {
    public static func save(_ planner: SemesterPlanner, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(planner)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    public static func load(from url: URL, defaultSemester: String = "Текущий семестр") -> SemesterPlanner {
        guard let data = try? Data(contentsOf: url) else {
            return SemesterPlanner(semesterName: defaultSemester)
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode(SemesterPlanner.self, from: data) {
            return decoded
        }
        return SemesterPlanner(semesterName: defaultSemester)
    }
}
