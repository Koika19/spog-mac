import Foundation

/// Kind of assignment a teacher gives to a group.
public enum AssignmentKind: String, Codable, CaseIterable, Identifiable {
    case lab
    case practice
    case homework
    case coursework
    case project
    case test
    case exam
    case other

    public var id: String { rawValue }

    public func displayTitle(for language: AppLanguage) -> String {
        switch (self, language) {
        case (.lab, .ru): return "Лабораторная"
        case (.lab, .en): return "Lab"
        case (.practice, .ru): return "Практическая"
        case (.practice, .en): return "Practice"
        case (.homework, .ru): return "Домашняя"
        case (.homework, .en): return "Homework"
        case (.coursework, .ru): return "Курсовая"
        case (.coursework, .en): return "Coursework"
        case (.project, .ru): return "Проект"
        case (.project, .en): return "Project"
        case (.test, .ru): return "Тест"
        case (.test, .en): return "Test"
        case (.exam, .ru): return "Экзамен"
        case (.exam, .en): return "Exam"
        case (.other, .ru): return "Другое"
        case (.other, .en): return "Other"
        }
    }

    public var symbolName: String {
        switch self {
        case .lab: return "flask.fill"
        case .practice: return "pencil.and.outline"
        case .homework: return "house.fill"
        case .coursework: return "doc.text.fill"
        case .project: return "square.stack.3d.up.fill"
        case .test: return "checklist"
        case .exam: return "graduationcap.fill"
        case .other: return "folder.fill"
        }
    }
}

/// A student group a teacher works with, e.g. "ИС-21" and the subject taught.
public struct TeacherGroup: Identifiable, Codable, Equatable {
    public let id: UUID
    public var number: String
    public var subject: String
    public var note: String

    public static let maxNumberLength = 32
    public static let maxSubjectLength = 80
    public static let maxNoteLength = 300

    public init(id: UUID = UUID(), number: String, subject: String = "", note: String = "") {
        self.id = id
        self.number = Self.clean(number, limit: Self.maxNumberLength)
        self.subject = Self.clean(subject, limit: Self.maxSubjectLength)
        self.note = Self.clean(note, limit: Self.maxNoteLength)
    }

    static func clean(_ raw: String, limit: Int) -> String {
        let collapsed = raw
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
        return String(collapsed.prefix(limit))
    }
}

/// One assignment for a group. `isPublished` distinguishes a draft from an
/// assignment already given to students.
public struct TeacherAssignment: Identifiable, Codable, Equatable {
    public let id: UUID
    public var groupID: UUID
    public var title: String
    public var kind: AssignmentKind
    public var details: String
    public var dueDate: Date?
    public var maxPoints: Int
    public var isPublished: Bool
    public var createdAt: Date

    public static let maxTitleLength = 120
    public static let maxDetailsLength = 2000
    public static let maxPointsLimit = 1000

    public init(
        id: UUID = UUID(),
        groupID: UUID,
        title: String,
        kind: AssignmentKind = .homework,
        details: String = "",
        dueDate: Date? = nil,
        maxPoints: Int = 100,
        isPublished: Bool = true,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.groupID = groupID
        self.title = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxTitleLength))
        self.kind = kind
        self.details = String(details.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxDetailsLength))
        self.dueDate = dueDate
        self.maxPoints = min(max(maxPoints, 0), Self.maxPointsLimit)
        self.isPublished = isPublished
        self.createdAt = createdAt
    }
}

/// Local teacher journal: groups and their assignments. Stored in `teachers.json`
/// next to the other Spog data files; no network access is involved.
public struct TeacherJournal: Codable, Equatable {
    public static let maxGroups = 100
    public static let maxAssignments = 1000

    public private(set) var groups: [TeacherGroup]
    public private(set) var assignments: [TeacherAssignment]

    public init(groups: [TeacherGroup] = [], assignments: [TeacherAssignment] = []) {
        var seenGroupIDs: Set<UUID> = []
        var cleanedGroups: [TeacherGroup] = []
        for group in groups {
            guard cleanedGroups.count < Self.maxGroups else { break }
            let number = TeacherGroup.clean(group.number, limit: TeacherGroup.maxNumberLength)
            guard !number.isEmpty, seenGroupIDs.insert(group.id).inserted else { continue }
            cleanedGroups.append(TeacherGroup(
                id: group.id,
                number: number,
                subject: group.subject,
                note: group.note
            ))
        }
        self.groups = cleanedGroups

        var seenAssignmentIDs: Set<UUID> = []
        var cleanedAssignments: [TeacherAssignment] = []
        for assignment in assignments {
            guard cleanedAssignments.count < Self.maxAssignments else { break }
            guard seenGroupIDs.contains(assignment.groupID),
                  seenAssignmentIDs.insert(assignment.id).inserted else { continue }
            let title = assignment.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { continue }
            cleanedAssignments.append(TeacherAssignment(
                id: assignment.id,
                groupID: assignment.groupID,
                title: title,
                kind: assignment.kind,
                details: assignment.details,
                dueDate: assignment.dueDate,
                maxPoints: assignment.maxPoints,
                isPublished: assignment.isPublished,
                createdAt: assignment.createdAt
            ))
        }
        self.assignments = cleanedAssignments
    }

    private enum CodingKeys: String, CodingKey {
        case groups, assignments
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let groups = (try? container.decodeIfPresent([TeacherGroup].self, forKey: .groups)) ?? []
        let assignments = (try? container.decodeIfPresent([TeacherAssignment].self, forKey: .assignments)) ?? []
        self.init(groups: groups, assignments: assignments)
    }

    // MARK: Groups

    @discardableResult
    public mutating func addGroup(number: String, subject: String = "", note: String = "") -> TeacherGroup? {
        guard groups.count < Self.maxGroups else { return nil }
        let cleanedNumber = TeacherGroup.clean(number, limit: TeacherGroup.maxNumberLength)
        guard !cleanedNumber.isEmpty else { return nil }
        let group = TeacherGroup(number: cleanedNumber, subject: subject, note: note)
        groups.append(group)
        return group
    }

    @discardableResult
    public mutating func updateGroup(id: UUID, number: String, subject: String, note: String) -> Bool {
        guard let index = groups.firstIndex(where: { $0.id == id }) else { return false }
        let cleanedNumber = TeacherGroup.clean(number, limit: TeacherGroup.maxNumberLength)
        guard !cleanedNumber.isEmpty else { return false }
        groups[index].number = cleanedNumber
        groups[index].subject = TeacherGroup.clean(subject, limit: TeacherGroup.maxSubjectLength)
        groups[index].note = TeacherGroup.clean(note, limit: TeacherGroup.maxNoteLength)
        return true
    }

    @discardableResult
    public mutating func removeGroup(id: UUID) -> Bool {
        guard groups.contains(where: { $0.id == id }) else { return false }
        groups.removeAll { $0.id == id }
        assignments.removeAll { $0.groupID == id }
        return true
    }

    public func group(id: UUID) -> TeacherGroup? {
        groups.first { $0.id == id }
    }

    // MARK: Assignments

    @discardableResult
    public mutating func addAssignment(
        groupID: UUID,
        title: String,
        kind: AssignmentKind = .homework,
        details: String = "",
        dueDate: Date? = nil,
        maxPoints: Int = 100,
        isPublished: Bool = true
    ) -> TeacherAssignment? {
        guard assignments.count < Self.maxAssignments, groups.contains(where: { $0.id == groupID }) else {
            return nil
        }
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedTitle.isEmpty else { return nil }
        let assignment = TeacherAssignment(
            groupID: groupID,
            title: cleanedTitle,
            kind: kind,
            details: details,
            dueDate: dueDate,
            maxPoints: maxPoints,
            isPublished: isPublished
        )
        assignments.append(assignment)
        return assignment
    }

    @discardableResult
    public mutating func updateAssignment(_ updated: TeacherAssignment) -> Bool {
        guard let index = assignments.firstIndex(where: { $0.id == updated.id }) else { return false }
        var candidate = assignments[index]
        candidate.groupID = groups.contains(where: { $0.id == updated.groupID }) ? updated.groupID : candidate.groupID
        candidate.title = String(updated.title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(TeacherAssignment.maxTitleLength))
        guard !candidate.title.isEmpty else { return false }
        candidate.kind = updated.kind
        candidate.details = String(updated.details.trimmingCharacters(in: .whitespacesAndNewlines).prefix(TeacherAssignment.maxDetailsLength))
        candidate.dueDate = updated.dueDate
        candidate.maxPoints = min(max(updated.maxPoints, 0), TeacherAssignment.maxPointsLimit)
        candidate.isPublished = updated.isPublished
        assignments[index] = candidate
        return true
    }

    @discardableResult
    public mutating func setPublished(id: UUID, published: Bool) -> Bool {
        guard let index = assignments.firstIndex(where: { $0.id == id }) else { return false }
        assignments[index].isPublished = published
        return true
    }

    @discardableResult
    public mutating func removeAssignment(id: UUID) -> Bool {
        let before = assignments.count
        assignments.removeAll { $0.id == id }
        return assignments.count != before
    }

    /// Assignments of one group: issued first, then by nearest deadline (undated
    /// last), then newest first.
    public func assignments(for groupID: UUID) -> [TeacherAssignment] {
        assignments
            .filter { $0.groupID == groupID }
            .sorted { lhs, rhs in
                if lhs.isPublished != rhs.isPublished { return lhs.isPublished }
                switch (lhs.dueDate, rhs.dueDate) {
                case let (left?, right?) where left != right:
                    return left < right
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                default:
                    return lhs.createdAt > rhs.createdAt
                }
            }
    }

    public var publishedCount: Int {
        assignments.filter(\.isPublished).count
    }

    public var draftCount: Int {
        assignments.filter { !$0.isPublished }.count
    }

    /// Number of published assignments whose deadline already passed.
    public func overdueCount(now: Date = Date()) -> Int {
        assignments.filter { assignment in
            guard assignment.isPublished, let due = assignment.dueDate else { return false }
            return due < now
        }.count
    }
}

public enum TeacherStore {
    public static let maximumFileBytes = 4 * 1024 * 1024

    public static func load(from url: URL) -> TeacherJournal {
        guard let data = readBounded(url), let journal = try? JSONDecoder().decode(TeacherJournal.self, from: data) else {
            return TeacherJournal()
        }
        return journal
    }

    public static func save(_ journal: TeacherJournal, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(journal)
        guard data.count <= maximumFileBytes else {
            throw CocoaError(.fileWriteOutOfSpace)
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    private static func readBounded(_ url: URL) -> Data? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attributes[.size] as? NSNumber,
              size.intValue <= maximumFileBytes else {
            return nil
        }
        return try? Data(contentsOf: url)
    }
}
