import Foundation

public enum AssessmentKind: String, Codable, CaseIterable {
    case exam
    case test
    case coursework

    public func displayTitle(for language: AppLanguage) -> String {
        let strings = PlannerStrings(language: language)
        switch self {
        case .exam: return strings.kindExam
        case .test: return strings.kindTest
        case .coursework: return strings.kindCoursework
        }
    }

    public var displayTitle: String {
        displayTitle(for: .current)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "exam", "Экзамен": self = .exam
        case "test", "Зачёт": self = .test
        case "coursework", "Курсовая": self = .coursework
        default:
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown AssessmentKind: \(raw)")
        }
    }
}

public enum TaskStatus: String, Codable, CaseIterable {
    case pending
    case inProgress
    case done

    public func displayTitle(for language: AppLanguage) -> String {
        let strings = PlannerStrings(language: language)
        switch self {
        case .pending: return strings.statusPending
        case .inProgress: return strings.statusInProgress
        case .done: return strings.statusDone
        }
    }

    public var displayTitle: String {
        displayTitle(for: .current)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "pending", "К выполнению": self = .pending
        case "inProgress", "В работе": self = .inProgress
        case "done", "Готово": self = .done
        default:
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown TaskStatus: \(raw)")
        }
    }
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

public enum AddTaskError: Error, Equatable {
    case emptyCourse
    case emptyTitle
    case duplicate
    case notFound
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
        (try? addTaskValidated(task)) != nil
    }

    public mutating func addTaskValidated(_ task: StudyTask) throws {
        let course = task.course.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !course.isEmpty else { throw AddTaskError.emptyCourse }
        guard !title.isEmpty else { throw AddTaskError.emptyTitle }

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
        guard !isDuplicate else { throw AddTaskError.duplicate }

        addCourse(course)
        tasks.append(normalized)
    }

    public mutating func updateTaskValidated(_ task: StudyTask) throws {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else {
            throw AddTaskError.notFound
        }
        let course = task.course.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !course.isEmpty else { throw AddTaskError.emptyCourse }
        guard !title.isEmpty else { throw AddTaskError.emptyTitle }

        let normalized = StudyTask(
            id: task.id,
            course: course,
            title: title,
            kind: task.kind,
            dueDate: task.dueDate,
            status: task.status
        )
        let isDuplicate = tasks.contains { existing in
            existing.id != normalized.id &&
            existing.course == normalized.course &&
            existing.title == normalized.title &&
            existing.kind == normalized.kind &&
            existing.dueDate == normalized.dueDate
        }
        guard !isDuplicate else { throw AddTaskError.duplicate }

        addCourse(course)
        tasks[index] = normalized
    }

    @discardableResult
    public mutating func removeTask(taskID: UUID) -> Bool {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return false }
        tasks.remove(at: index)
        return true
    }

    public mutating func setStatus(taskID: UUID, status: TaskStatus) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        tasks[index].status = status
    }

    public mutating func markDone(taskID: UUID) {
        setStatus(taskID: taskID, status: .done)
    }

    /// Active tasks due on the given calendar day, sorted by due time.
    public func tasks(on date: Date, calendar: Calendar = .current) -> [StudyTask] {
        let startOfDay = calendar.startOfDay(for: date)
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else { return [] }
        return tasks
            .filter { $0.status != .done && $0.dueDate >= startOfDay && $0.dueDate < nextDay }
            .sorted { $0.dueDate < $1.dueDate }
    }

    /// Active tasks that are overdue relative to the start of the reference day.
    public func overdueTasks(from referenceDate: Date, calendar: Calendar = .current) -> [StudyTask] {
        let startOfDay = calendar.startOfDay(for: referenceDate)
        return tasks
            .filter { $0.status != .done && $0.dueDate < startOfDay }
            .sorted { $0.dueDate < $1.dueDate }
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

public struct PlannerLoadResult: Equatable {
    public let planner: SemesterPlanner
    public let warning: String?
    public let backupURL: URL?
    public let canOverwriteStorage: Bool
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

    public static func loadResult(from url: URL, defaultSemester: String? = nil, locale: Locale = .current) -> PlannerLoadResult {
        let strings = PlannerStrings.forLocale(locale)
        let semesterName = defaultSemester ?? strings.defaultSemester
        guard FileManager.default.fileExists(atPath: url.path) else {
            return PlannerLoadResult(planner: SemesterPlanner(semesterName: semesterName), warning: nil, backupURL: nil, canOverwriteStorage: true)
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            return PlannerLoadResult(
                planner: SemesterPlanner(semesterName: semesterName),
                warning: strings.readWarning(error.localizedDescription),
                backupURL: nil,
                canOverwriteStorage: false
            )
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let decoded = try decoder.decode(SemesterPlanner.self, from: data)
            return PlannerLoadResult(planner: decoded, warning: nil, backupURL: nil, canOverwriteStorage: true)
        } catch {
            let backupURL = url.deletingLastPathComponent()
                .appendingPathComponent("planner.corrupted-\(Int(Date().timeIntervalSince1970)).json")
            do {
                try data.write(to: backupURL, options: .atomic)
                return PlannerLoadResult(
                    planner: SemesterPlanner(semesterName: semesterName),
                    warning: strings.corruptedBackupWarning(backupURL.lastPathComponent),
                    backupURL: backupURL,
                    canOverwriteStorage: true
                )
            } catch let backupError {
                return PlannerLoadResult(
                    planner: SemesterPlanner(semesterName: semesterName),
                    warning: strings.corruptedNoBackupWarning(backupError.localizedDescription),
                    backupURL: nil,
                    canOverwriteStorage: false
                )
            }
        }
    }

    public static func load(from url: URL, defaultSemester: String? = nil, locale: Locale = .current) -> SemesterPlanner {
        loadResult(from: url, defaultSemester: defaultSemester, locale: locale).planner
    }
}
