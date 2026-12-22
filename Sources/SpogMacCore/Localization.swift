import Foundation

/// App languages supported by the first localization wave (RU/EN).
public enum AppLanguage: String, CaseIterable, Equatable {
    case ru
    case en

    /// Resolves the app language from a locale. Russian locales use RU;
    /// every other locale falls back to English.
    public static func resolve(locale: Locale) -> AppLanguage {
        let code = locale.language.languageCode?.identifier.lowercased()
        if code == "ru" {
            return .ru
        }
        let identifier = locale.identifier.lowercased()
        if identifier == "ru" || identifier.hasPrefix("ru_") || identifier.hasPrefix("ru-") {
            return .ru
        }
        return .en
    }

    public static var current: AppLanguage {
        resolve(locale: .current)
    }
}

/// String tables and lookup with English fallback.
public enum Localization {
    public static let english: [String: String] = [
        "window.title": "Spog Mac — Semester Planner",
        "app.tagline": "Study calmly, ship on time",
        "section.add": "New task",
        "section.overview": "Overview",
        "stats.progress": "Semester progress",
        "stats.total": "Total",
        "stats.active": "Active",
        "stats.done": "Done",
        "label.due": "Due",
        "placeholder.course": "e.g. Calculus",
        "placeholder.task": "e.g. Final exam",
        "empty.title": "Nothing here yet",
        "empty.subtitle": "Add a task above and it will show up here.",
        "empty.allTitle": "No tasks yet",
        "empty.allSubtitle": "Create your first task to start planning the semester.",
        "field.course": "Course",
        "field.task": "Task",
        "picker.type": "Type",
        "button.add": "Add",
        "button.edit": "Edit",
        "button.delete": "Delete",
        "button.save": "Save",
        "button.cancel": "Cancel",
        "heading.all": "All tasks",
        "heading.next7": "Next 7 days",
        "toggle.showAll": "Show all",
        "kind.exam": "Exam",
        "kind.test": "Test",
        "kind.coursework": "Coursework",
        "status.pending": "Pending",
        "status.inProgress": "In Progress",
        "status.done": "Done",
        "semester.default": "Current Semester",
        "status.added": "Added: %@ — %@",
        "status.updated": "Updated: %@ — %@",
        "status.deleted": "Deleted: %@ — %@",
        "confirm.deleteTitle": "Delete task?",
        "confirm.deleteMessage": "“%@ — %@” will be removed from the planner.",
        "error.emptyCourse": "Enter a course name.",
        "error.emptyTitle": "Enter a task title.",
        "error.duplicate": "Duplicate task.",
        "error.notFound": "Task not found.",
        "error.generic": "Error: %@",
        "error.saveBlocked": "Saving blocked: recover the original file first.",
        "error.saveFailed": "Save failed: %@",
        "warning.read": "Failed to read planner file (saving blocked): %@",
        "warning.corruptedBackup": "Planner file corrupted; backup saved to %@.",
        "warning.corruptedNoBackup": "Planner file corrupted and backup failed (saving blocked): %@",
    ]

    public static let russian: [String: String] = [
        "window.title": "Spog Mac — Планер семестра",
        "app.tagline": "Учись спокойно, сдавай вовремя",
        "section.add": "Новое задание",
        "section.overview": "Обзор",
        "stats.progress": "Прогресс семестра",
        "stats.total": "Всего",
        "stats.active": "В работе",
        "stats.done": "Готово",
        "label.due": "Срок",
        "placeholder.course": "Например, матанализ",
        "placeholder.task": "Например, экзамен",
        "empty.title": "Пока пусто",
        "empty.subtitle": "Добавьте задание выше — оно появится здесь.",
        "empty.allTitle": "Заданий пока нет",
        "empty.allSubtitle": "Создайте первое задание, чтобы начать планировать семестр.",
        "field.course": "Предмет",
        "field.task": "Задание",
        "picker.type": "Тип",
        "button.add": "Добавить",
        "button.edit": "Изменить",
        "button.delete": "Удалить",
        "button.save": "Сохранить",
        "button.cancel": "Отмена",
        "heading.all": "Все задания",
        "heading.next7": "Ближайшие 7 дней",
        "toggle.showAll": "Показать все",
        "kind.exam": "Экзамен",
        "kind.test": "Зачёт",
        "kind.coursework": "Курсовая",
        "status.pending": "К выполнению",
        "status.inProgress": "В работе",
        "status.done": "Готово",
        "semester.default": "Текущий семестр",
        "status.added": "Добавлено: %@ — %@",
        "status.updated": "Обновлено: %@ — %@",
        "status.deleted": "Удалено: %@ — %@",
        "confirm.deleteTitle": "Удалить задание?",
        "confirm.deleteMessage": "«%@ — %@» будет удалено из планера.",
        "error.emptyCourse": "Укажите название предмета.",
        "error.emptyTitle": "Укажите название задания.",
        "error.duplicate": "Такое задание уже есть.",
        "error.notFound": "Задание не найдено.",
        "error.generic": "Ошибка: %@",
        "error.saveBlocked": "Запись заблокирована: сначала восстановите исходный файл.",
        "error.saveFailed": "Не удалось сохранить: %@",
        "warning.read": "Не удалось прочитать файл расписания (запись заблокирована): %@",
        "warning.corruptedBackup": "Файл расписания повреждён; копия сохранена в %@.",
        "warning.corruptedNoBackup": "Файл расписания повреждён, копию создать не удалось (запись заблокирована): %@",
    ]

    /// Looks up a key for the requested language and falls back to English
    /// when the translation is missing, then to the key itself.
    public static func text(
        _ key: String,
        language: AppLanguage,
        russian: [String: String] = russian,
        english: [String: String] = english
    ) -> String {
        switch language {
        case .ru:
            return russian[key] ?? english[key] ?? key
        case .en:
            return english[key] ?? key
        }
    }
}

/// Typed accessors for all user-facing planner strings.
public struct PlannerStrings: Equatable {
    public let language: AppLanguage

    public init(language: AppLanguage) {
        self.language = language
    }

    public static func forLocale(_ locale: Locale) -> PlannerStrings {
        PlannerStrings(language: AppLanguage.resolve(locale: locale))
    }

    private func text(_ key: String) -> String {
        Localization.text(key, language: language)
    }

    private func format(_ key: String, _ arguments: String...) -> String {
        let format = text(key)
        let args = arguments.map { $0 as CVarArg }
        return String(format: format, arguments: args)
    }

    public var windowTitle: String { text("window.title") }
    public var appTagline: String { text("app.tagline") }
    public var addSectionTitle: String { text("section.add") }
    public var overviewSectionTitle: String { text("section.overview") }
    public var progressTitle: String { text("stats.progress") }
    public var totalStat: String { text("stats.total") }
    public var activeStat: String { text("stats.active") }
    public var doneStat: String { text("stats.done") }
    public var dueLabel: String { text("label.due") }
    public var coursePlaceholder: String { text("placeholder.course") }
    public var taskPlaceholder: String { text("placeholder.task") }
    public var emptyTitle: String { text("empty.title") }
    public var emptySubtitle: String { text("empty.subtitle") }
    public var emptyAllTitle: String { text("empty.allTitle") }
    public var emptyAllSubtitle: String { text("empty.allSubtitle") }
    public var courseField: String { text("field.course") }
    public var taskField: String { text("field.task") }
    public var typePicker: String { text("picker.type") }
    public var addButton: String { text("button.add") }
    public var editButton: String { text("button.edit") }
    public var deleteButton: String { text("button.delete") }
    public var saveButton: String { text("button.save") }
    public var cancelButton: String { text("button.cancel") }
    public var allTasksHeading: String { text("heading.all") }
    public var nextSevenDaysHeading: String { text("heading.next7") }
    public var showAllToggle: String { text("toggle.showAll") }
    public var defaultSemester: String { text("semester.default") }

    public var kindExam: String { text("kind.exam") }
    public var kindTest: String { text("kind.test") }
    public var kindCoursework: String { text("kind.coursework") }

    public var statusPending: String { text("status.pending") }
    public var statusInProgress: String { text("status.inProgress") }
    public var statusDone: String { text("status.done") }

    public func addedMessage(course: String, title: String) -> String {
        format("status.added", course, title)
    }
    public func updatedMessage(course: String, title: String) -> String {
        format("status.updated", course, title)
    }
    public func deletedMessage(course: String, title: String) -> String {
        format("status.deleted", course, title)
    }
    public var deleteConfirmTitle: String { text("confirm.deleteTitle") }
    public func deleteConfirmMessage(course: String, title: String) -> String {
        format("confirm.deleteMessage", course, title)
    }

    public var emptyCourseError: String { text("error.emptyCourse") }
    public var emptyTitleError: String { text("error.emptyTitle") }
    public var duplicateError: String { text("error.duplicate") }
    public var notFoundError: String { text("error.notFound") }
    public func genericError(_ detail: String) -> String { format("error.generic", detail) }
    public var saveBlockedError: String { text("error.saveBlocked") }
    public func saveFailedError(_ detail: String) -> String { format("error.saveFailed", detail) }

    public func readWarning(_ detail: String) -> String { format("warning.read", detail) }
    public func corruptedBackupWarning(_ backupName: String) -> String {
        format("warning.corruptedBackup", backupName)
    }
    public func corruptedNoBackupWarning(_ detail: String) -> String {
        format("warning.corruptedNoBackup", detail)
    }
}
