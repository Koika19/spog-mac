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

        // App shell
        "module.home": "Home",
        "module.planner": "Planner",
        "module.focus": "Focus",
        "module.notes": "Notes",
        "module.materials": "Materials",
        "module.settings": "Settings",
        "module.guide": "Guide",
        "guide.title": "Guide",
        "guide.subtitle": "What each module and command does.",
        "guide.modules": "Modules",
        "guide.commands": "Commands",
        "guide.command": "Command",
        "guide.shortcut": "Shortcut",
        "guide.whatItDoes": "What it does",
        "guide.customize": "Every shortcut can be changed or turned off in Settings → Commands.",
        "guide.openSettings": "Customize shortcuts",
        "guide.off": "Off",
        "guide.tips": "Tips",
        "guide.tip1": "Press ⌘1–⌘5 to jump between modules.",
        "guide.tip2": "Drop a folder onto Materials to link it in one step.",
        "guide.tip3": "A task can have a due time: an exam at 10:00 shows its time on Home.",
        "guide.tip4": "Disabled modules are hidden and do not run.",
        "command.openHome": "Go to Home",
        "command.openPlanner": "Open planner",
        "command.openFocus": "Open focus timer",
        "command.openNotes": "Open notes",
        "command.openMaterials": "Open materials",
        "command.openSettings": "Open settings",
        "command.newTask": "New task",
        "command.newNote": "New note",
        "command.toggleFocus": "Start or pause focus",
        "command.openHomeDetails": "Overview of today's plan, deadlines, and modules.",
        "command.openPlannerDetails": "Tasks, deadlines, and the class timetable.",
        "command.openFocusDetails": "Open the focus timer with its current interval.",
        "command.openNotesDetails": "Open local notes and the search field.",
        "command.openMaterialsDetails": "Linked folders with labs, submissions, and theory prep.",
        "command.openSettingsDetails": "Modules, appearance, data, and shortcuts.",
        "command.newTaskDetails": "Opens the planner form for a new task.",
        "command.newNoteDetails": "Creates a note and opens the editor.",
        "command.toggleFocusDetails": "Starts or pauses the current focus session.",
        "settings.shortcuts": "Commands",
        "settings.shortcutsHint": "Choose your own key combinations. Turn all modifiers off to disable a shortcut.",
        "settings.shortcut.key": "Key",
        "settings.shortcut.modifiers": "Modifiers",
        "settings.shortcutsReset": "Reset to defaults",
        "settings.shortcutConflict": "This combination is already used by “%@”.",
        "settings.shortcutInvalid": "Choose a key and at least one modifier.",
        "settings.shortcutsResetDone": "Shortcuts reset to defaults.",
        "settings.shortcutDisabled": "Off",
        "settings.keyDisabled": "No key",
        "home.greeting": "Welcome to Spog",
        "home.subtitle": "Everything you need, in one calm place.",
        "home.upcoming": "Upcoming deadlines",
        "home.noUpcoming": "No deadlines in the next 7 days.",
        "home.recentNotes": "Recent notes",
        "home.noNotes": "No notes yet.",
        "home.focusIdle": "Ready when you are",
        "home.startFocus": "Start focus",
        "home.openPlanner": "Open planner",
        "home.deadlinesSoon": "Deadlines soon",
        "home.deadlinesSoonSub": "Tasks that need attention in the next 3 days",
        "home.deadlinesSoonOverdue": "Overdue tasks need attention too",
        "work.subtitle": "Projects, deadlines, and comments — not only for study.",
        "work.add": "Add item",
        "work.itemName": "Item name",
        "work.hasDeadline": "Set a deadline",
        "work.deadline": "Deadline",
        "work.noItemsTitle": "No work items yet",
        "work.noItemsSubtitle": "Add a project, task, or event with a deadline to keep it in view.",
        "work.noDeadline": "No deadline",
        "work.comments": "Comments",
        "work.noComments": "No comments yet",
        "work.addComment": "Add comment",
        "work.commentPlaceholder": "Write a comment…",
        "work.deleteItem": "Delete item",
        "work.deleteComment": "Delete comment",
        "work.itemsCount": "%d items",
        "work.commentAdded": "Comment added.",

        "home.openNotes": "Open notes",
        "home.openMaterials": "Open materials",
        "home.materialsDisabled": "Materials are turned off in Settings.",
        "home.workDisabled": "Work projects are turned off in Settings.",
        "home.materialsSummary": "%d folders linked",
        "home.plannerDisabled": "Planner is turned off in Settings.",
        "home.notesDisabled": "Notes are turned off in Settings.",
        "home.focusDisabled": "Focus timer is turned off in Settings.",
        "home.noModulesTitle": "All modules are off",
        "home.noModulesSubtitle": "Enable what you need in Settings — the app stays quiet otherwise.",
        "home.openSettings": "Open settings",
        "home.sessionsDone": "Completed focus sessions: %d",

        // Focus
        "focus.title": "Focus timer",
        "focus.subtitle": "Work in calm intervals, then take a break.",
        "focus.phase.work": "Focus",
        "focus.phase.shortBreak": "Short break",
        "focus.phase.longBreak": "Long break",
        "focus.start": "Start",
        "focus.pause": "Pause",
        "focus.resume": "Resume",
        "focus.reset": "Reset",
        "focus.skip": "Skip",
        "focus.workMinutes": "Focus, min",
        "focus.breakMinutes": "Break, min",
        "focus.longBreakMinutes": "Long break, min",
        "focus.cycles": "Sessions before long break",
        "focus.cycle": "Session %d of %d",
        "focus.completed": "Completed focus sessions: %d",
        "focus.hint": "The timer runs locally; nothing is sent anywhere.",
        "focus.inProgress": "Focus in progress",

        // Notes
        "notes.title": "Notes",
        "notes.subtitle": "Local notes, saved on this Mac.",
        "notes.new": "New note",
        "notes.search": "Search notes",
        "notes.titlePlaceholder": "Note title",
        "notes.bodyPlaceholder": "Write something…",
        "notes.emptyTitle": "No notes yet",
        "notes.emptySubtitle": "Create a note to keep ideas, lecture summaries, or to-dos.",
        "notes.emptySelection": "Select a note or create a new one.",
        "notes.noResults": "Nothing found",
        "notes.untitled": "Untitled note",
        "notes.deleted": "Note deleted.",
        "notes.deleteConfirmTitle": "Delete note?",
        "notes.deleteConfirmMessage": "“%@” will be removed from this Mac.",
        "notes.updated": "Edited %@",

        // Materials
        "materials.title": "Submission materials",
        "materials.subtitle": "Link folders with labs, reports, or theory prep materials.",
        "materials.addFolder": "Add folder…",
        "materials.emptyTitle": "No folders linked",
        "materials.emptySubtitle": "Choose a folder with lab work, submission files, or theory notes and it will appear here.",
        "materials.emptySelection": "Select a folder to see its files.",
        "materials.emptyFolder": "This folder is empty.",
        "materials.openInFinder": "Open in Finder",
        "materials.rename": "Rename",
        "materials.remove": "Remove link",
        "materials.removeConfirmTitle": "Remove folder link?",
        "materials.removeConfirmMessage": "“%@” will no longer be shown here. Files on disk are not deleted.",
        "materials.removed": "Folder link removed.",
        "materials.added": "Folder linked: %@",
        "materials.renamed": "Renamed to %@",
        "materials.missingFolder": "Folder not found on this Mac.",
        "materials.error.emptyName": "Enter a folder name.",
        "materials.error.emptyPath": "Choose a folder.",
        "materials.error.duplicate": "This folder is already linked.",
        "materials.error.notFound": "Folder not found.",
        "materials.error.readFailed": "Could not read folder: %@",
        "materials.error.saveFailed": "Could not save materials: %@",
        "materials.itemsCount": "%d items",
        "materials.renameTitle": "Folder name",
        "materials.namePlaceholder": "e.g. Physics labs",
        "materials.nameField": "Name",
        "materials.categoryLabel": "Category",
        "materials.category.submission": "Submission",
        "materials.category.theory": "Theory prep",
        "materials.category.other": "Other",
        "materials.filter.all": "All",
        "materials.categoryBadge.submission": "For submission",
        "materials.categoryBadge.theory": "Theory prep",
        "materials.categoryBadge.other": "Other",

        // Settings
        "settings.title": "Settings",
        "settings.subtitle": "Turn modules on or off. Disabled modules are hidden and do not run.",
        "settings.modules": "Modules",
        "settings.module.planner.desc": "Semester planner with courses, deadlines, and statuses.",
        "settings.module.focus.desc": "Configurable focus and break timer.",
        "settings.module.notes.desc": "Local notes with search.",
        "settings.module.materials.desc": "Linked folders with lab work, submissions, and theory prep.",
        "module.clipboard": "Clipboard",
        "module.work": "Work",
        "module.displays": "Displays",
        "settings.module.displays.desc": "Save display arrangements and switch between them with one click.",
        "home.displaysDisabled": "Display presets are turned off in Settings.",
        "displays.subtitle": "Save how your displays are arranged and switch presets when you move your laptop.",
        "displays.saveTitle": "Save current arrangement",
        "displays.namePlaceholder": "Preset name, e.g. \"Laptop below\"",
        "displays.save": "Save current",
        "displays.apply": "Apply",
        "displays.applied": "Display arrangement applied.",
        "displays.applyFailed": "Could not change display arrangement: %@",
        "displays.saved": "Preset saved.",
        "displays.deleted": "Preset deleted.",
        "displays.emptyTitle": "No display presets yet",
        "displays.emptySubtitle": "Arrange displays in System Settings, come back, and save the arrangement as a preset.",
        "displays.delete": "Delete preset",
        "displays.current": "Current arrangement",
        "displays.placements": "%d displays",
        "displays.nameRequired": "Enter a preset name.",
        "displays.duplicateName": "A preset with this name already exists.",
        "displays.noDisplays": "No active displays found.",
        "displays.applyNoMatch": "None of the saved displays are connected right now.",
        "displays.hint": "Presets are stored locally in displays.json and applied through the system display configuration.",
        "settings.module.work.desc": "Projects and deadlines for work and personal projects.",
        "home.clipboardDisabled": "Clipboard history is turned off in Settings.",
        "home.clipboardSummary": "%d saved items",
        "home.openClipboard": "Open clipboard",
        "home.clipboardOptIn": "Off by default",
        "clip.subtitle": "Recent copied text, stored only on this Mac.",
        "clip.optInTitle": "Clipboard history is off",
        "clip.optInSubtitle": "Turn it on only if you want Spog to remember copied text. It never reads the clipboard while off or paused.",
        "clip.enable": "Turn on",
        "clip.paused": "Paused — new copies are not saved",
        "clip.pause": "Pause",
        "clip.resume": "Resume",
        "clip.search": "Search clipboard history",
        "clip.emptyTitle": "Nothing saved yet",
        "clip.emptySubtitle": "Copy text in any app and it will appear here.",
        "clip.noResults": "Nothing found",
        "clip.pin": "Pin",
        "clip.unpin": "Unpin",
        "clip.copy": "Copy",
        "clip.copied": "Copied to clipboard.",
        "clip.delete": "Delete",
        "clip.clearAll": "Clear history",
        "clip.clearUnpinned": "Clear unpinned",
        "clip.confirmClear": "Clear all clipboard history?",
        "clip.confirmClearMessage": "This cannot be undone. Pinned items will also be removed.",
        "clip.skipSecrets": "Skip passwords and tokens",
        "clip.maxItems": "Max items",
        "clip.retention": "Keep for, days",
        "clip.settings": "History settings",
        "clip.privacyNote": "Stored locally in clipboard.json. Not included in backups. Cleared with all data.",
        "clip.pinned": "Pinned",
        "clip.localOnly": "Only on this Mac",
        "clip.characters": "%d chars",
        "sidebar.clipboardPause": "Paused",
        "sidebar.today": "Today",
        "settings.data": "Data",
        "settings.dataHint": "Everything is stored locally in Application Support/SpogMac.",
        "settings.export": "Export planner…",
        "settings.deleteAll": "Delete all data…",
        "settings.deleteConfirmTitle": "Delete all data?",
        "settings.deleteConfirmMessage": "This removes the planner, notes, and settings from this Mac and cannot be undone.",
        "settings.deleted": "All data deleted.",
        "settings.exported": "Planner exported.",
        "settings.exportFailed": "Export failed: %@",
        "settings.deleteFailed": "Delete failed: %@",
        "settings.language": "Language",
        "settings.languageHint": "Follows the system language (Русский / English).",
        "section.menu": "Sections",
        "planner.search": "Search tasks",
        "planner.tab.tasks": "Tasks",
        "planner.tab.schedule": "Timetable",
        "home.today": "Today's plan",
        "home.quick.task": "New task",
        "home.quick.note": "New note",
        "home.quick.focus": "Focus",
        "home.stat.today": "Today",
        "home.stat.todaySub": "tasks due",
        "home.stat.overdue": "Overdue",
        "home.stat.overdueSub": "needs attention",
        "home.stat.overdueClear": "all clear",
        "home.stat.week": "This week",
        "home.stat.weekSub": "deadlines",
        "home.stat.progress": "Progress",
        "home.timeline.now": "Now",
        "home.timeline.inMinutes": "In %d min",
        "home.timeline.allDay": "All day",
        "home.timeline.freeTitle": "A free day",
        "home.timeline.freeSub": "No classes or deadlines today.",
        "home.seeAll": "See all",
        "sidebar.workspace": "Workspace",
        "sidebar.more": "More",
        "sidebar.tagline": "Study, calmly",
        "sidebar.focus": "Focus",
        "due.today": "Today",
        "due.tomorrow": "Tomorrow",
        "due.inMinutes": "In %d min",
        "due.inDays": "In %d d",
        "due.overdue": "Overdue",
        "due.overdueDays": "%d d overdue",
        "due.done": "Done",
        "notes.characters": "Characters: %d",
        "notes.edited": "Edited",
        "focus.focusOn": "Working on",
        "focus.tab.focus": "Focus",
        "focus.tab.timer": "Timer",
        "focus.tab.eyeRest": "Eye rest",
        "timer.subtitle": "A simple countdown for anything.",
        "timer.label": "Timer",
        "timer.finished": "Time is up!",
        "timer.duration": "Duration, min",
        "timer.hint": "Runs locally. When the time is up, Spog plays a sound.",
        "timer.finishedHint": "The countdown has finished.",
        "eyeRest.title": "Eye-rest reminder",
        "eyeRest.subtitle": "A gentle reminder to look away from the screen for a moment.",
        "eyeRest.enable": "Enable reminders",
        "eyeRest.interval": "Remind every, min",
        "eyeRest.snooze": "Snooze, min",
        "eyeRest.quiet": "Quiet hours",
        "eyeRest.quietFrom": "From",
        "eyeRest.quietTo": "To",
        "eyeRest.next": "Next reminder in",
        "eyeRest.paused": "Paused",
        "eyeRest.dueTitle": "Time for a short eye rest",
        "eyeRest.dueSubtitle": "Look into the distance for a little while, then come back.",
        "eyeRest.done": "Done",
        "eyeRest.snoozeButton": "Snooze",
        "eyeRest.quietActive": "Quiet hours — reminders are paused",
        "eyeRest.disclaimer": "A neutral break reminder. It is not medical advice and does not promise to improve vision.",
        "eyeRest.bannerAction": "Open eye rest",
        "materials.emptyFolderSub": "Files you put here will show up.",
        "menu.open": "Open Spog",
        "schedule.inProgress": "In progress",
        "home.week": "Deadlines this week",
        "home.noToday": "Nothing scheduled for today.",
        "home.classesToday": "Classes today",
        "home.tasksToday": "Due today",
        "home.viewSchedule": "Open timetable",
        "schedule.title": "Class timetable",
        "schedule.subtitle": "Regular classes for the week.",
        "schedule.add": "Add class",
        "schedule.field.course": "Subject",
        "schedule.field.room": "Room",
        "schedule.field.weekday": "Day",
        "schedule.field.start": "Starts",
        "schedule.field.end": "Ends",
        "schedule.field.note": "Note",
        "schedule.placeholder.course": "e.g. Calculus",
        "schedule.placeholder.room": "e.g. 301",
        "schedule.placeholder.note": "Optional",
        "schedule.emptyTitle": "No classes yet",
        "schedule.emptySubtitle": "Add your weekly classes to see them on Home.",
        "schedule.added": "Class added: %@",
        "schedule.updated": "Class updated: %@",
        "schedule.deleted": "Class deleted: %@",
        "schedule.deleteConfirmTitle": "Delete class?",
        "schedule.deleteConfirmMessage": "“%@” will be removed from the timetable.",
        "schedule.error.emptyCourse": "Enter a subject name.",
        "schedule.error.invalidTime": "End time must be later than start time.",
        "schedule.error.duplicate": "This class already exists.",
        "schedule.error.notFound": "Class not found.",
        "schedule.timeRange": "%@–%@",
        "weekday.monday": "Monday",
        "weekday.tuesday": "Tuesday",
        "weekday.wednesday": "Wednesday",
        "weekday.thursday": "Thursday",
        "weekday.friday": "Friday",
        "weekday.saturday": "Saturday",
        "weekday.sunday": "Sunday",
        "home.overdue": "Overdue: %d",
        "focus.task": "Working on",
        "focus.noTask": "No task",
        "focus.markDone": "Mark done",
        "focus.taskDone": "Task marked done.",
        "materials.dropHint": "Drop folders here to link them.",
        "materials.copyPath": "Copy path",
        "materials.copied": "Path copied.",
        "settings.openFolder": "Show data folder",
        "settings.exportBackup": "Export backup…",
        "settings.importBackup": "Import backup…",
        "settings.exportedBackup": "Backup exported. Open it on your iPhone to continue there.",
        "settings.importConfirmTitle": "Replace planner data?",
        "settings.importConfirmMessage": "The backup will replace the current planner and timetable. Notes will be merged, keeping the newer version for matching IDs.",
        "settings.imported": "Backup imported: %d tasks, %d classes.",
        "settings.importFailed": "Import failed: %@",
        "settings.importCancelled": "Import cancelled.",
        "ios.title": "Spog",
        "ios.tab.today": "Today",
        "ios.tab.tasks": "Tasks",
        "ios.tab.timetable": "Timetable",
        "ios.tab.more": "More",
        "ios.addTask": "New task",
        "ios.editTask": "Edit task",
        "ios.noTasks": "Nothing planned",
        "ios.sync": "Move between Mac and iPhone",
        "ios.syncHint": "Export a backup on one device and import it on the other. Automatic sync is not implemented yet.",
        "ios.export": "Export backup",
        "ios.import": "Import backup",
        "ios.importConfirmTitle": "Replace data?",
        "ios.importConfirmMessage": "The backup will replace the planner and timetable on this iPhone.",
        "ios.storageWarning": "Could not read saved data: %@",
        "ios.about": "About",
        "ios.aboutText": "Spog keeps the planner and timetable on this device. No account, no network requests.",
        "ios.focusOnMac": "The focus timer and notes are available in the Mac app.",
        "layout.default": "Default",
        "layout.sidebarLeft": "Sidebar left",
        "layout.sidebarRight": "Sidebar right",
        "layout.sidebarBottom": "Bottom bar",
        "settings.layout": "Window layout",
        "settings.layoutPosition": "Navigation",
        "settings.layoutWidth": "Sidebar width",
        "settings.appearance": "Appearance",
        "settings.palette": "Color palette",
        "settings.appearance.system": "System",
        "settings.appearance.light": "Light",
        "settings.appearance.dark": "Dark",
        "settings.palette.blue": "Blue",
        "settings.palette.violet": "Violet",
        "settings.palette.pink": "Pink",
        "settings.palette.orange": "Orange",
        "settings.palette.green": "Green",
        "settings.palette.graphite": "Graphite",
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

        // App shell
        "module.home": "Главная",
        "module.planner": "Планер",
        "module.focus": "Фокус",
        "module.notes": "Заметки",
        "module.materials": "Материалы",
        "module.settings": "Настройки",
        "module.guide": "Справка",
        "guide.title": "Справка",
        "guide.subtitle": "Что делает каждый модуль и команда.",
        "guide.modules": "Модули",
        "guide.commands": "Команды",
        "guide.command": "Команда",
        "guide.shortcut": "Сочетание",
        "guide.whatItDoes": "Что делает",
        "guide.customize": "Любое сочетание можно изменить или отключить в «Настройки → Команды».",
        "guide.openSettings": "Настроить сочетания",
        "guide.off": "Выкл.",
        "guide.tips": "Подсказки",
        "guide.tip1": "Нажимайте ⌘1–⌘5, чтобы переключаться между модулями.",
        "guide.tip2": "Перетащите папку в «Материалы», чтобы подключить её за один шаг.",
        "guide.tip3": "У задания может быть время: экзамен в 10:00 покажет время на главной.",
        "guide.tip4": "Выключенные модули скрыты и не работают.",
        "command.openHome": "Перейти на главную",
        "command.openPlanner": "Открыть планер",
        "command.openFocus": "Открыть таймер фокуса",
        "command.openNotes": "Открыть заметки",
        "command.openMaterials": "Открыть материалы",
        "command.openSettings": "Открыть настройки",
        "command.newTask": "Новое задание",
        "command.newNote": "Новая заметка",
        "command.toggleFocus": "Начать или поставить фокус на паузу",
        "command.openHomeDetails": "Обзор плана на сегодня, дедлайнов и модулей.",
        "command.openPlannerDetails": "Задания, дедлайны и расписание пар.",
        "command.openFocusDetails": "Открыть таймер фокуса с текущим интервалом.",
        "command.openNotesDetails": "Открыть локальные заметки и поиск.",
        "command.openMaterialsDetails": "Подключённые папки с лабораторными, сдачей и теорией.",
        "command.openSettingsDetails": "Модули, оформление, данные и сочетания клавиш.",
        "command.newTaskDetails": "Открывает форму нового задания в планере.",
        "command.newNoteDetails": "Создаёт заметку и открывает редактор.",
        "command.toggleFocusDetails": "Запускает или ставит на паузу текущую сессию фокуса.",
        "settings.shortcuts": "Команды",
        "settings.shortcutsHint": "Выберите свои сочетания клавиш. Выключите все модификаторы, чтобы отключить сочетание.",
        "settings.shortcut.key": "Клавиша",
        "settings.shortcut.modifiers": "Модификаторы",
        "settings.shortcutsReset": "Сбросить по умолчанию",
        "settings.shortcutConflict": "Это сочетание уже занято: «%@».",
        "settings.shortcutInvalid": "Выберите клавишу и хотя бы один модификатор.",
        "settings.shortcutsResetDone": "Сочетания сброшены по умолчанию.",
        "settings.shortcutDisabled": "Выкл.",
        "settings.keyDisabled": "Без клавиши",
        "home.greeting": "Добро пожаловать в Spog",
        "home.subtitle": "Всё нужное — в одном спокойном месте.",
        "home.upcoming": "Ближайшие сроки",
        "home.noUpcoming": "На ближайшие 7 дней сроков нет.",
        "home.recentNotes": "Последние заметки",
        "home.noNotes": "Заметок пока нет.",
        "home.focusIdle": "Готово, когда вы готовы",
        "home.startFocus": "Начать фокус",
        "home.openPlanner": "Открыть планер",
        "home.deadlinesSoon": "Скоро дедлайны",
        "home.deadlinesSoonSub": "Задания, требующие внимания в ближайшие 3 дня",
        "home.deadlinesSoonOverdue": "Просроченные задания тоже требуют внимания",
        "work.subtitle": "Проекты, дедлайны и комментарии — не только для учёбы.",
        "work.add": "Добавить",
        "work.itemName": "Название",
        "work.hasDeadline": "Указать дедлайн",
        "work.deadline": "Дедлайн",
        "work.noItemsTitle": "Пока нет рабочих дел",
        "work.noItemsSubtitle": "Добавьте проект, задачу или событие с дедлайном, чтобы держать их перед глазами.",
        "work.noDeadline": "Без дедлайна",
        "work.comments": "Комментарии",
        "work.noComments": "Комментариев пока нет",
        "work.addComment": "Добавить комментарий",
        "work.commentPlaceholder": "Написать комментарий…",
        "work.deleteItem": "Удалить",
        "work.deleteComment": "Удалить комментарий",
        "work.itemsCount": "Элементов: %d",
        "work.commentAdded": "Комментарий добавлен.",

        "home.openNotes": "Открыть заметки",
        "home.openMaterials": "Открыть материалы",
        "home.materialsDisabled": "Материалы выключены в настройках.",
        "home.workDisabled": "Рабочие проекты выключены в настройках.",
        "home.materialsSummary": "Папок подключено: %d",
        "home.plannerDisabled": "Планер выключен в настройках.",
        "home.notesDisabled": "Заметки выключены в настройках.",
        "home.focusDisabled": "Таймер фокуса выключен в настройках.",
        "home.noModulesTitle": "Все модули выключены",
        "home.noModulesSubtitle": "Включите нужное в настройках — в остальное время приложение не мешает.",
        "home.openSettings": "Открыть настройки",
        "home.sessionsDone": "Пройдено сессий фокуса: %d",

        // Focus
        "focus.title": "Таймер фокуса",
        "focus.subtitle": "Работайте спокойными интервалами, затем отдыхайте.",
        "focus.phase.work": "Фокус",
        "focus.phase.shortBreak": "Короткий перерыв",
        "focus.phase.longBreak": "Длинный перерыв",
        "focus.start": "Начать",
        "focus.pause": "Пауза",
        "focus.resume": "Продолжить",
        "focus.reset": "Сбросить",
        "focus.skip": "Пропустить",
        "focus.workMinutes": "Фокус, мин",
        "focus.breakMinutes": "Перерыв, мин",
        "focus.longBreakMinutes": "Длинный перерыв, мин",
        "focus.cycles": "Сессий до длинного перерыва",
        "focus.cycle": "Сессия %d из %d",
        "focus.completed": "Пройдено сессий фокуса: %d",
        "focus.hint": "Таймер работает локально; данные никуда не отправляются.",
        "focus.inProgress": "Идёт фокус",

        // Notes
        "notes.title": "Заметки",
        "notes.subtitle": "Локальные заметки, сохранённые на этом Mac.",
        "notes.new": "Новая заметка",
        "notes.search": "Поиск по заметкам",
        "notes.titlePlaceholder": "Заголовок заметки",
        "notes.bodyPlaceholder": "Напишите что-нибудь…",
        "notes.emptyTitle": "Заметок пока нет",
        "notes.emptySubtitle": "Создайте заметку для идей, конспектов или списка дел.",
        "notes.emptySelection": "Выберите заметку или создайте новую.",
        "notes.noResults": "Ничего не найдено",
        "notes.untitled": "Заметка без названия",
        "notes.deleted": "Заметка удалена.",
        "notes.deleteConfirmTitle": "Удалить заметку?",
        "notes.deleteConfirmMessage": "«%@» будет удалена с этого Mac.",
        "notes.updated": "Изменено %@",

        // Materials
        "materials.title": "Материалы для сдачи",
        "materials.subtitle": "Подключите папки с лабораторными, отчётами или материалами для подготовки к теории.",
        "materials.addFolder": "Добавить папку…",
        "materials.emptyTitle": "Папки не подключены",
        "materials.emptySubtitle": "Выберите папку с лабораторными, файлами для сдачи или материалами по теории — она появится здесь.",
        "materials.emptySelection": "Выберите папку, чтобы увидеть её файлы.",
        "materials.emptyFolder": "В этой папке пока пусто.",
        "materials.openInFinder": "Открыть в Finder",
        "materials.rename": "Переименовать",
        "materials.remove": "Открепить",
        "materials.removeConfirmTitle": "Открепить папку?",
        "materials.removeConfirmMessage": "«%@» больше не будет показываться здесь. Файлы на диске не удаляются.",
        "materials.removed": "Папка откреплена.",
        "materials.added": "Папка подключена: %@",
        "materials.renamed": "Новое название: %@",
        "materials.missingFolder": "Папка не найдена на этом Mac.",
        "materials.error.emptyName": "Укажите название папки.",
        "materials.error.emptyPath": "Выберите папку.",
        "materials.error.duplicate": "Эта папка уже подключена.",
        "materials.error.notFound": "Папка не найдена.",
        "materials.error.readFailed": "Не удалось прочитать папку: %@",
        "materials.error.saveFailed": "Не удалось сохранить материалы: %@",
        "materials.itemsCount": "Элементов: %d",
        "materials.renameTitle": "Название папки",
        "materials.namePlaceholder": "Например, лабораторные по физике",
        "materials.nameField": "Название",
        "materials.categoryLabel": "Категория",
        "materials.category.submission": "Для сдачи",
        "materials.category.theory": "Подготовка к теории",
        "materials.category.other": "Другое",
        "materials.filter.all": "Все",
        "materials.categoryBadge.submission": "На сдачу",
        "materials.categoryBadge.theory": "К теории",
        "materials.categoryBadge.other": "Другое",

        // Settings
        "settings.title": "Настройки",
        "settings.subtitle": "Включайте и выключайте модули. Выключенные скрыты и не работают.",
        "settings.modules": "Модули",
        "settings.module.planner.desc": "Планер семестра с предметами, сроками и статусами.",
        "settings.module.focus.desc": "Настраиваемый таймер фокуса и перерывов.",
        "settings.module.notes.desc": "Локальные заметки с поиском.",
        "settings.module.materials.desc": "Подключённые папки с лабораторными, работами на сдачу и теорией.",
        "module.clipboard": "Буфер обмена",
        "module.work": "Работа",
        "module.displays": "Дисплеи",
        "settings.module.displays.desc": "Сохраняйте расстановки дисплеев и переключайте их в один клик.",
        "home.displaysDisabled": "Пресеты дисплеев выключены в настройках.",
        "displays.subtitle": "Сохраните расположение дисплеев и переключайте пресеты, когда переставляете ноутбук.",
        "displays.saveTitle": "Сохранить текущую расстановку",
        "displays.namePlaceholder": "Название пресета, например «Ноутбук снизу»",
        "displays.save": "Сохранить текущую",
        "displays.apply": "Применить",
        "displays.applied": "Расстановка дисплеев применена.",
        "displays.applyFailed": "Не удалось изменить расстановку дисплеев: %@",
        "displays.saved": "Пресет сохранён.",
        "displays.deleted": "Пресет удалён.",
        "displays.emptyTitle": "Пресетов дисплеев пока нет",
        "displays.emptySubtitle": "Расставьте дисплеи в системных настройках, вернитесь сюда и сохраните расстановку как пресет.",
        "displays.delete": "Удалить пресет",
        "displays.current": "Текущая расстановка",
        "displays.placements": "Дисплеев: %d",
        "displays.nameRequired": "Введите название пресета.",
        "displays.duplicateName": "Пресет с таким названием уже есть.",
        "displays.noDisplays": "Активные дисплеи не найдены.",
        "displays.applyNoMatch": "Ни один из сохранённых дисплеев сейчас не подключён.",
        "displays.hint": "Пресеты хранятся локально в displays.json и применяются через системную конфигурацию дисплеев.",
        "settings.module.work.desc": "Проекты и дедлайны для работы и личных проектов.",
        "home.clipboardDisabled": "История буфера выключена в настройках.",
        "home.openClipboard": "Открыть буфер",
        "home.clipboardOptIn": "Выключено по умолчанию",
        "clip.subtitle": "Недавно скопированный текст — хранится только на этом Mac.",
        "clip.optInTitle": "История буфера выключена",
        "clip.optInSubtitle": "Включайте, только если хотите, чтобы Spog запоминал скопированный текст. Выключенный или приостановленный модуль не читает буфер.",
        "clip.enable": "Включить",
        "clip.paused": "Пауза — новые копии не сохраняются",
        "clip.pause": "Пауза",
        "clip.resume": "Продолжить",
        "clip.search": "Поиск по истории буфера",
        "clip.emptyTitle": "Пока ничего нет",
        "clip.emptySubtitle": "Скопируйте текст в любом приложении — он появится здесь.",
        "clip.noResults": "Ничего не найдено",
        "clip.pin": "Закрепить",
        "clip.unpin": "Открепить",
        "clip.copy": "Скопировать",
        "clip.copied": "Скопировано в буфер.",
        "clip.delete": "Удалить",
        "clip.clearAll": "Очистить историю",
        "clip.clearUnpinned": "Удалить незакреплённые",
        "clip.confirmClear": "Очистить всю историю буфера?",
        "clip.confirmClearMessage": "Действие необратимо. Закреплённые записи тоже будут удалены.",
        "clip.skipSecrets": "Пропускать пароли и токены",
        "clip.maxItems": "Максимум записей",
        "clip.retention": "Хранить, дней",
        "clip.settings": "Настройки истории",
        "clip.privacyNote": "Хранится локально в clipboard.json. Не попадает в резервные копии. Удаляется вместе со всеми данными.",
        "clip.pinned": "Закреплено",
        "clip.localOnly": "Только на этом Mac",
        "clip.characters": "Символов: %d",
        "sidebar.clipboardPause": "Пауза",
        "sidebar.today": "Сегодня",
        "settings.data": "Данные",
        "settings.dataHint": "Всё хранится локально в Application Support/SpogMac.",
        "settings.export": "Экспортировать планер…",
        "settings.deleteAll": "Удалить все данные…",
        "settings.deleteConfirmTitle": "Удалить все данные?",
        "settings.deleteConfirmMessage": "Планер, заметки и настройки будут удалены с этого Mac без возможности отмены.",
        "settings.deleted": "Все данные удалены.",
        "settings.exported": "Планер экспортирован.",
        "settings.exportFailed": "Не удалось экспортировать: %@",
        "settings.deleteFailed": "Не удалось удалить: %@",
        "settings.language": "Язык",
        "settings.languageHint": "Следует за языком системы (Русский / English).",
        "section.menu": "Разделы",
        "planner.search": "Поиск по заданиям",
        "planner.tab.tasks": "Задания",
        "planner.tab.schedule": "Расписание",
        "home.today": "План на сегодня",
        "home.quick.task": "Новое задание",
        "home.quick.note": "Новая заметка",
        "home.quick.focus": "Фокус",
        "home.stat.today": "Сегодня",
        "home.stat.todaySub": "заданий к сроку",
        "home.stat.overdue": "Просрочено",
        "home.stat.overdueSub": "требует внимания",
        "home.stat.overdueClear": "всё в порядке",
        "home.stat.week": "На неделе",
        "home.stat.weekSub": "дедлайнов",
        "home.stat.progress": "Прогресс",
        "home.timeline.now": "Сейчас",
        "home.timeline.inMinutes": "Через %d мин",
        "home.timeline.allDay": "Весь день",
        "home.timeline.freeTitle": "Свободный день",
        "home.timeline.freeSub": "На сегодня нет пар и дедлайнов.",
        "home.seeAll": "Все задания",
        "sidebar.workspace": "Рабочее пространство",
        "sidebar.more": "Ещё",
        "sidebar.tagline": "Учёба без хаоса",
        "sidebar.focus": "Фокус",
        "due.today": "Сегодня",
        "due.tomorrow": "Завтра",
        "due.inMinutes": "Через %d мин",
        "due.inDays": "Через %d дн.",
        "due.overdue": "Просрочено",
        "due.overdueDays": "Просрочено на %d дн.",
        "due.done": "Готово",
        "notes.characters": "Символов: %d",
        "notes.edited": "Изменено",
        "focus.focusOn": "Работаю над",
        "focus.tab.focus": "Фокус",
        "focus.tab.timer": "Таймер",
        "focus.tab.eyeRest": "Отдых для глаз",
        "timer.subtitle": "Простой таймер обратного отсчёта для любых дел.",
        "timer.label": "Таймер",
        "timer.finished": "Время вышло!",
        "timer.duration": "Длительность, мин",
        "timer.hint": "Работает локально. Когда время выйдет, Spog подаст звук.",
        "timer.finishedHint": "Обратный отсчёт завершён.",
        "eyeRest.title": "Отдых для глаз",
        "eyeRest.subtitle": "Мягкое напоминание на секунду отвести взгляд от экрана.",
        "eyeRest.enable": "Включить напоминания",
        "eyeRest.interval": "Напоминать каждые, мин",
        "eyeRest.snooze": "Отложить, мин",
        "eyeRest.quiet": "Тихие часы",
        "eyeRest.quietFrom": "С",
        "eyeRest.quietTo": "До",
        "eyeRest.next": "Следующее напоминание через",
        "eyeRest.paused": "На паузе",
        "eyeRest.dueTitle": "Пора немного отдохнуть глазами",
        "eyeRest.dueSubtitle": "Немного посмотрите вдаль, затем возвращайтесь.",
        "eyeRest.done": "Готово",
        "eyeRest.snoozeButton": "Отложить",
        "eyeRest.quietActive": "Тихие часы — напоминания на паузе",
        "eyeRest.disclaimer": "Нейтральное напоминание о перерыве. Это не медицинская рекомендация и не обещание улучшить зрение.",
        "eyeRest.bannerAction": "Открыть отдых для глаз",
        "materials.emptyFolderSub": "Файлы, которые вы сюда положите, появятся здесь.",
        "menu.open": "Открыть Spog",
        "schedule.inProgress": "Сейчас идёт",
        "home.week": "Дедлайны на неделю",
        "home.noToday": "На сегодня ничего не запланировано.",
        "home.classesToday": "Пары сегодня",
        "home.tasksToday": "Сдать сегодня",
        "home.viewSchedule": "Открыть расписание",
        "schedule.title": "Расписание пар",
        "schedule.subtitle": "Постоянные пары на неделю.",
        "schedule.add": "Добавить пару",
        "schedule.field.course": "Предмет",
        "schedule.field.room": "Аудитория",
        "schedule.field.weekday": "День",
        "schedule.field.start": "Начало",
        "schedule.field.end": "Конец",
        "schedule.field.note": "Заметка",
        "schedule.placeholder.course": "Например, матанализ",
        "schedule.placeholder.room": "Например, 301",
        "schedule.placeholder.note": "Необязательно",
        "schedule.emptyTitle": "Пар пока нет",
        "schedule.emptySubtitle": "Добавьте пары на неделю, чтобы видеть их на главной.",
        "schedule.added": "Пара добавлена: %@",
        "schedule.updated": "Пара обновлена: %@",
        "schedule.deleted": "Пара удалена: %@",
        "schedule.deleteConfirmTitle": "Удалить пару?",
        "schedule.deleteConfirmMessage": "«%@» будет удалена из расписания.",
        "schedule.error.emptyCourse": "Укажите название предмета.",
        "schedule.error.invalidTime": "Время окончания должно быть позже начала.",
        "schedule.error.duplicate": "Такая пара уже есть.",
        "schedule.error.notFound": "Пара не найдена.",
        "schedule.timeRange": "%@–%@",
        "weekday.monday": "Понедельник",
        "weekday.tuesday": "Вторник",
        "weekday.wednesday": "Среда",
        "weekday.thursday": "Четверг",
        "weekday.friday": "Пятница",
        "weekday.saturday": "Суббота",
        "weekday.sunday": "Воскресенье",
        "home.overdue": "Просрочено: %d",
        "focus.task": "Задача",
        "focus.noTask": "Без задания",
        "focus.markDone": "Отметить готовым",
        "focus.taskDone": "Задание отмечено готовым.",
        "materials.dropHint": "Перетащите сюда папки, чтобы подключить.",
        "materials.copyPath": "Скопировать путь",
        "materials.copied": "Путь скопирован.",
        "settings.openFolder": "Показать папку данных",
        "settings.exportBackup": "Экспортировать резервную копию…",
        "settings.importBackup": "Импортировать резервную копию…",
        "settings.exportedBackup": "Копия экспортирована. Откройте её на iPhone, чтобы продолжить там.",
        "settings.importConfirmTitle": "Заменить данные планера?",
        "settings.importConfirmMessage": "Копия заменит текущий планер и расписание. Заметки будут объединены, при совпадении ID сохранится более свежая версия.",
        "settings.imported": "Копия импортирована: заданий — %d, пар — %d.",
        "settings.importFailed": "Не удалось импортировать: %@",
        "settings.importCancelled": "Импорт отменён.",
        "ios.title": "Spog",
        "ios.tab.today": "Сегодня",
        "ios.tab.tasks": "Задания",
        "ios.tab.timetable": "Расписание",
        "ios.tab.more": "Ещё",
        "ios.addTask": "Новое задание",
        "ios.editTask": "Изменить задание",
        "ios.noTasks": "Ничего не запланировано",
        "ios.sync": "Перенос между Mac и iPhone",
        "ios.syncHint": "Экспортируйте резервную копию на одном устройстве и импортируйте на другом. Автоматическая синхронизация пока не реализована.",
        "ios.export": "Экспортировать копию",
        "ios.import": "Импортировать копию",
        "ios.importConfirmTitle": "Заменить данные?",
        "ios.importConfirmMessage": "Резервная копия заменит планер и расписание на этом iPhone.",
        "ios.storageWarning": "Не удалось прочитать сохранённые данные: %@",
        "ios.about": "О приложении",
        "ios.aboutText": "Spog хранит планер и расписание на этом устройстве. Без аккаунта и сетевых запросов.",
        "ios.focusOnMac": "Таймер фокуса и заметки доступны в приложении для Mac.",
        "layout.default": "По умолчанию",
        "layout.sidebarLeft": "Сайдбар слева",
        "layout.sidebarRight": "Сайдбар справа",
        "layout.sidebarBottom": "Панель снизу",
        "settings.layout": "Раскладка окна",
        "settings.layoutPosition": "Навигация",
        "settings.layoutWidth": "Ширина сайдбара",
        "settings.appearance": "Оформление",
        "settings.palette": "Цветовая гамма",
        "settings.appearance.system": "Как в системе",
        "settings.appearance.light": "Светлая",
        "settings.appearance.dark": "Тёмная",
        "settings.palette.blue": "Синяя",
        "settings.palette.violet": "Фиолетовая",
        "settings.palette.pink": "Розовая",
        "settings.palette.orange": "Оранжевая",
        "settings.palette.green": "Зелёная",
        "settings.palette.graphite": "Графит",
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

    // MARK: - App shell

    public var moduleHome: String { text("module.home") }
    public var modulePlanner: String { text("module.planner") }
    public var moduleFocus: String { text("module.focus") }
    public var moduleNotes: String { text("module.notes") }
    public var moduleMaterials: String { text("module.materials") }
    public var moduleSettings: String { text("module.settings") }
    public var moduleGuide: String { text("module.guide") }
    public var guideTitle: String { text("guide.title") }
    public var guideSubtitle: String { text("guide.subtitle") }
    public var guideModules: String { text("guide.modules") }
    public var guideCommands: String { text("guide.commands") }
    public var guideCommand: String { text("guide.command") }
    public var guideShortcut: String { text("guide.shortcut") }
    public var guideWhatItDoes: String { text("guide.whatItDoes") }
    public var guideCustomize: String { text("guide.customize") }
    public var guideOpenSettings: String { text("guide.openSettings") }
    public var guideOff: String { text("guide.off") }
    public var guideTips: String { text("guide.tips") }
    public var guideTip1: String { text("guide.tip1") }
    public var guideTip2: String { text("guide.tip2") }
    public var guideTip3: String { text("guide.tip3") }
    public var guideTip4: String { text("guide.tip4") }
    public var commandOpenHome: String { text("command.openHome") }
    public var commandOpenPlanner: String { text("command.openPlanner") }
    public var commandOpenFocus: String { text("command.openFocus") }
    public var commandOpenNotes: String { text("command.openNotes") }
    public var commandOpenMaterials: String { text("command.openMaterials") }
    public var commandOpenSettings: String { text("command.openSettings") }
    public var commandNewTask: String { text("command.newTask") }
    public var commandNewNote: String { text("command.newNote") }
    public var commandToggleFocus: String { text("command.toggleFocus") }
    public var commandOpenHomeDetails: String { text("command.openHomeDetails") }
    public var commandOpenPlannerDetails: String { text("command.openPlannerDetails") }
    public var commandOpenFocusDetails: String { text("command.openFocusDetails") }
    public var commandOpenNotesDetails: String { text("command.openNotesDetails") }
    public var commandOpenMaterialsDetails: String { text("command.openMaterialsDetails") }
    public var commandOpenSettingsDetails: String { text("command.openSettingsDetails") }
    public var commandNewTaskDetails: String { text("command.newTaskDetails") }
    public var commandNewNoteDetails: String { text("command.newNoteDetails") }
    public var commandToggleFocusDetails: String { text("command.toggleFocusDetails") }
    public var settingsShortcuts: String { text("settings.shortcuts") }
    public var settingsShortcutsHint: String { text("settings.shortcutsHint") }
    public var settingsShortcutKey: String { text("settings.shortcut.key") }
    public var settingsShortcutModifiers: String { text("settings.shortcut.modifiers") }
    public var settingsShortcutsReset: String { text("settings.shortcutsReset") }
    public func settingsShortcutConflict(_ title: String) -> String {
        format("settings.shortcutConflict", title)
    }
    public var settingsShortcutInvalid: String { text("settings.shortcutInvalid") }
    public var settingsShortcutsResetDone: String { text("settings.shortcutsResetDone") }
    public var settingsShortcutDisabled: String { text("settings.shortcutDisabled") }
    public var settingsKeyDisabled: String { text("settings.keyDisabled") }
    public var homeGreeting: String { text("home.greeting") }
    public var homeSubtitle: String { text("home.subtitle") }
    public var homeUpcoming: String { text("home.upcoming") }
    public var homeNoUpcoming: String { text("home.noUpcoming") }
    public var homeRecentNotes: String { text("home.recentNotes") }
    public var homeNoNotes: String { text("home.noNotes") }
    public var homeFocusIdle: String { text("home.focusIdle") }
    public var homeStartFocus: String { text("home.startFocus") }
    public var homeOpenPlanner: String { text("home.openPlanner") }
    public var homeDeadlinesSoon: String { text("home.deadlinesSoon") }
    public var homeDeadlinesSoonSub: String { text("home.deadlinesSoonSub") }
    public var homeDeadlinesSoonOverdue: String { text("home.deadlinesSoonOverdue") }
    public var workSubtitle: String { text("work.subtitle") }
    public var workAdd: String { text("work.add") }
    public var workItemName: String { text("work.itemName") }
    public var workHasDeadline: String { text("work.hasDeadline") }
    public var workDeadline: String { text("work.deadline") }
    public var workNoItemsTitle: String { text("work.noItemsTitle") }
    public var workNoItemsSubtitle: String { text("work.noItemsSubtitle") }
    public var workNoDeadline: String { text("work.noDeadline") }
    public var workComments: String { text("work.comments") }
    public var workNoComments: String { text("work.noComments") }
    public var workAddComment: String { text("work.addComment") }
    public var workCommentPlaceholder: String { text("work.commentPlaceholder") }
    public var workDeleteItem: String { text("work.deleteItem") }
    public var workDeleteComment: String { text("work.deleteComment") }
    public func workItemsCount(_ count: Int) -> String {
        String(format: text("work.itemsCount"), String(count))
    }
    public var workCommentAdded: String { text("work.commentAdded") }
    public var homeOpenNotes: String { text("home.openNotes") }
    public var homeOpenMaterials: String { text("home.openMaterials") }
    public var homeMaterialsDisabled: String { text("home.materialsDisabled") }
    public var homeWorkDisabled: String { text("home.workDisabled") }
    public func homeMaterialsSummary(_ count: Int) -> String {
        String(format: text("home.materialsSummary"), count)
    }
    public var homePlannerDisabled: String { text("home.plannerDisabled") }
    public var homeNotesDisabled: String { text("home.notesDisabled") }
    public var homeFocusDisabled: String { text("home.focusDisabled") }
    public var homeNoModulesTitle: String { text("home.noModulesTitle") }
    public var homeNoModulesSubtitle: String { text("home.noModulesSubtitle") }
    public var homeOpenSettings: String { text("home.openSettings") }
    public func homeSessionsDone(_ count: Int) -> String {
        String(format: text("home.sessionsDone"), count)
    }

    // MARK: - Focus

    public var focusTitle: String { text("focus.title") }
    public var focusSubtitle: String { text("focus.subtitle") }
    public var focusPhaseWork: String { text("focus.phase.work") }
    public var focusPhaseShortBreak: String { text("focus.phase.shortBreak") }
    public var focusPhaseLongBreak: String { text("focus.phase.longBreak") }
    public var focusStart: String { text("focus.start") }
    public var focusPause: String { text("focus.pause") }
    public var focusResume: String { text("focus.resume") }
    public var focusReset: String { text("focus.reset") }
    public var focusSkip: String { text("focus.skip") }
    public var focusWorkMinutes: String { text("focus.workMinutes") }
    public var focusBreakMinutes: String { text("focus.breakMinutes") }
    public var focusLongBreakMinutes: String { text("focus.longBreakMinutes") }
    public var focusCycles: String { text("focus.cycles") }
    public func focusCycle(_ number: Int, of total: Int) -> String {
        String(format: text("focus.cycle"), number, total)
    }
    public func focusCompleted(_ count: Int) -> String {
        String(format: text("focus.completed"), count)
    }
    public var focusHint: String { text("focus.hint") }
    public var focusInProgress: String { text("focus.inProgress") }

    // MARK: - Notes

    public var notesTitle: String { text("notes.title") }
    public var notesSubtitle: String { text("notes.subtitle") }
    public var notesNew: String { text("notes.new") }
    public var notesSearch: String { text("notes.search") }
    public var notesTitlePlaceholder: String { text("notes.titlePlaceholder") }
    public var notesBodyPlaceholder: String { text("notes.bodyPlaceholder") }
    public var notesEmptyTitle: String { text("notes.emptyTitle") }
    public var notesEmptySubtitle: String { text("notes.emptySubtitle") }
    public var notesEmptySelection: String { text("notes.emptySelection") }
    public var notesNoResults: String { text("notes.noResults") }
    public var notesUntitled: String { text("notes.untitled") }
    public var notesDeleted: String { text("notes.deleted") }
    public var notesDeleteConfirmTitle: String { text("notes.deleteConfirmTitle") }
    public func notesDeleteConfirmMessage(_ title: String) -> String {
        format("notes.deleteConfirmMessage", title)
    }
    public func notesUpdated(_ date: String) -> String {
        format("notes.updated", date)
    }

    // MARK: - Settings

    public var settingsTitle: String { text("settings.title") }
    public var settingsSubtitle: String { text("settings.subtitle") }
    public var settingsModules: String { text("settings.modules") }
    public var settingsPlannerDesc: String { text("settings.module.planner.desc") }
    public var settingsFocusDesc: String { text("settings.module.focus.desc") }
    public var settingsNotesDesc: String { text("settings.module.notes.desc") }
    public var settingsMaterialsDesc: String { text("settings.module.materials.desc") }
    public var materialsTitle: String { text("materials.title") }
    public var materialsSubtitle: String { text("materials.subtitle") }
    public var materialsAddFolder: String { text("materials.addFolder") }
    public var materialsEmptyTitle: String { text("materials.emptyTitle") }
    public var materialsEmptySubtitle: String { text("materials.emptySubtitle") }
    public var materialsEmptySelection: String { text("materials.emptySelection") }
    public var materialsEmptyFolder: String { text("materials.emptyFolder") }
    public var materialsOpenInFinder: String { text("materials.openInFinder") }
    public var materialsRename: String { text("materials.rename") }
    public var materialsRemove: String { text("materials.remove") }
    public var materialsRemoveConfirmTitle: String { text("materials.removeConfirmTitle") }
    public func materialsRemoveConfirmMessage(_ title: String) -> String {
        format("materials.removeConfirmMessage", title)
    }
    public var materialsRemoved: String { text("materials.removed") }
    public func materialsAdded(_ name: String) -> String { format("materials.added", name) }
    public func materialsRenamed(_ name: String) -> String { format("materials.renamed", name) }
    public var materialsMissingFolder: String { text("materials.missingFolder") }
    public var materialsEmptyNameError: String { text("materials.error.emptyName") }
    public var materialsEmptyPathError: String { text("materials.error.emptyPath") }
    public var materialsDuplicateError: String { text("materials.error.duplicate") }
    public var materialsNotFoundError: String { text("materials.error.notFound") }
    public func materialsReadFailed(_ detail: String) -> String { format("materials.error.readFailed", detail) }
    public func materialsSaveFailed(_ detail: String) -> String { format("materials.error.saveFailed", detail) }
    public func materialsItemsCount(_ count: Int) -> String {
        String(format: text("materials.itemsCount"), count)
    }
    public var materialsRenameTitle: String { text("materials.renameTitle") }
    public var materialsNamePlaceholder: String { text("materials.namePlaceholder") }
    public var materialsNameField: String { text("materials.nameField") }
    public var materialsCategoryLabel: String { text("materials.categoryLabel") }
    public var materialsCategorySubmission: String { text("materials.category.submission") }
    public var materialsCategoryTheory: String { text("materials.category.theory") }
    public var materialsCategoryOther: String { text("materials.category.other") }
    public var materialsFilterAll: String { text("materials.filter.all") }
    public func materialsCategoryBadge(_ category: MaterialCategory) -> String {
        switch category {
        case .submission: return text("materials.categoryBadge.submission")
        case .theory: return text("materials.categoryBadge.theory")
        case .other: return text("materials.categoryBadge.other")
        }
    }
    public var settingsData: String { text("settings.data") }
    public var settingsDataHint: String { text("settings.dataHint") }
    public var settingsExport: String { text("settings.export") }
    public var settingsDeleteAll: String { text("settings.deleteAll") }
    public var settingsDeleteConfirmTitle: String { text("settings.deleteConfirmTitle") }
    public var settingsDeleteConfirmMessage: String { text("settings.deleteConfirmMessage") }
    public var settingsDeleted: String { text("settings.deleted") }
    public var settingsExported: String { text("settings.exported") }
    public func settingsExportFailed(_ detail: String) -> String { format("settings.exportFailed", detail) }
    public func settingsDeleteFailed(_ detail: String) -> String { format("settings.deleteFailed", detail) }
    public var settingsLanguage: String { text("settings.language") }
    public var settingsLanguageHint: String { text("settings.languageHint") }
    public var sectionMenu: String { text("section.menu") }
    public var plannerSearch: String { text("planner.search") }
    public var plannerTabTasks: String { text("planner.tab.tasks") }
    public var plannerTabSchedule: String { text("planner.tab.schedule") }
    public var homeToday: String { text("home.today") }
    public var homeQuickTask: String { text("home.quick.task") }
    public var homeQuickNote: String { text("home.quick.note") }
    public var homeQuickFocus: String { text("home.quick.focus") }
    public var homeStatToday: String { text("home.stat.today") }
    public var homeStatTodaySub: String { text("home.stat.todaySub") }
    public var homeStatOverdue: String { text("home.stat.overdue") }
    public var homeStatOverdueSub: String { text("home.stat.overdueSub") }
    public var homeStatOverdueClear: String { text("home.stat.overdueClear") }
    public var homeStatWeek: String { text("home.stat.week") }
    public var homeStatWeekSub: String { text("home.stat.weekSub") }
    public var homeStatProgress: String { text("home.stat.progress") }
    public var homeTimelineNow: String { text("home.timeline.now") }
    public func homeTimelineInMinutes(_ minutes: Int) -> String { format("home.timeline.inMinutes", String(minutes)) }
    public var homeTimelineAllDay: String { text("home.timeline.allDay") }
    public var homeTimelineFreeTitle: String { text("home.timeline.freeTitle") }
    public var homeTimelineFreeSub: String { text("home.timeline.freeSub") }
    public var homeSeeAll: String { text("home.seeAll") }
    public var sidebarWorkspace: String { text("sidebar.workspace") }
    public var sidebarMore: String { text("sidebar.more") }
    public var sidebarTagline: String { text("sidebar.tagline") }
    public var sidebarFocus: String { text("sidebar.focus") }
    public var dueToday: String { text("due.today") }
    public var dueTomorrow: String { text("due.tomorrow") }
    public func dueInMinutes(_ minutes: Int) -> String { format("due.inMinutes", String(minutes)) }
    public func dueInDays(_ days: Int) -> String { format("due.inDays", String(days)) }
    public var dueOverdue: String { text("due.overdue") }
    public func dueOverdueDays(_ days: Int) -> String { format("due.overdueDays", String(days)) }
    public var dueDone: String { text("due.done") }
    public func notesCharacters(_ count: Int) -> String { format("notes.characters", String(count)) }
    public var notesEdited: String { text("notes.edited") }
    public var focusFocusOn: String { text("focus.focusOn") }
    public var focusTabFocus: String { text("focus.tab.focus") }
    public var focusTabTimer: String { text("focus.tab.timer") }
    public var focusTabEyeRest: String { text("focus.tab.eyeRest") }
    public var timerSubtitle: String { text("timer.subtitle") }
    public var timerLabel: String { text("timer.label") }
    public var timerFinished: String { text("timer.finished") }
    public var timerDuration: String { text("timer.duration") }
    public var timerHint: String { text("timer.hint") }
    public var timerFinishedHint: String { text("timer.finishedHint") }
    public var eyeRestTitle: String { text("eyeRest.title") }
    public var eyeRestSubtitle: String { text("eyeRest.subtitle") }
    public var eyeRestEnable: String { text("eyeRest.enable") }
    public var eyeRestInterval: String { text("eyeRest.interval") }
    public var eyeRestSnooze: String { text("eyeRest.snooze") }
    public var eyeRestQuiet: String { text("eyeRest.quiet") }
    public var eyeRestQuietFrom: String { text("eyeRest.quietFrom") }
    public var eyeRestQuietTo: String { text("eyeRest.quietTo") }
    public var eyeRestNext: String { text("eyeRest.next") }
    public var eyeRestPaused: String { text("eyeRest.paused") }
    public var eyeRestDueTitle: String { text("eyeRest.dueTitle") }
    public var eyeRestDueSubtitle: String { text("eyeRest.dueSubtitle") }
    public var eyeRestDone: String { text("eyeRest.done") }
    public var eyeRestSnoozeButton: String { text("eyeRest.snoozeButton") }
    public var eyeRestQuietActive: String { text("eyeRest.quietActive") }
    public var eyeRestDisclaimer: String { text("eyeRest.disclaimer") }
    public var eyeRestBannerAction: String { text("eyeRest.bannerAction") }
    public var materialsEmptyFolderSub: String { text("materials.emptyFolderSub") }
    public var menuOpen: String { text("menu.open") }
    public var scheduleInProgress: String { text("schedule.inProgress") }
    public var homeWeek: String { text("home.week") }
    public var homeNoToday: String { text("home.noToday") }
    public var homeClassesToday: String { text("home.classesToday") }
    public var homeTasksToday: String { text("home.tasksToday") }
    public var homeViewSchedule: String { text("home.viewSchedule") }
    public var scheduleTitle: String { text("schedule.title") }
    public var scheduleSubtitle: String { text("schedule.subtitle") }
    public var scheduleAdd: String { text("schedule.add") }
    public var scheduleCourseField: String { text("schedule.field.course") }
    public var scheduleRoomField: String { text("schedule.field.room") }
    public var scheduleWeekdayField: String { text("schedule.field.weekday") }
    public var scheduleStartField: String { text("schedule.field.start") }
    public var scheduleEndField: String { text("schedule.field.end") }
    public var scheduleNoteField: String { text("schedule.field.note") }
    public var scheduleCoursePlaceholder: String { text("schedule.placeholder.course") }
    public var scheduleRoomPlaceholder: String { text("schedule.placeholder.room") }
    public var scheduleNotePlaceholder: String { text("schedule.placeholder.note") }
    public var scheduleEmptyTitle: String { text("schedule.emptyTitle") }
    public var scheduleEmptySubtitle: String { text("schedule.emptySubtitle") }
    public func scheduleAdded(_ title: String) -> String { format("schedule.added", title) }
    public func scheduleUpdated(_ title: String) -> String { format("schedule.updated", title) }
    public func scheduleDeleted(_ title: String) -> String { format("schedule.deleted", title) }
    public var scheduleDeleteConfirmTitle: String { text("schedule.deleteConfirmTitle") }
    public func scheduleDeleteConfirmMessage(_ title: String) -> String {
        format("schedule.deleteConfirmMessage", title)
    }
    public var scheduleEmptyCourseError: String { text("schedule.error.emptyCourse") }
    public var scheduleInvalidTimeError: String { text("schedule.error.invalidTime") }
    public var scheduleDuplicateError: String { text("schedule.error.duplicate") }
    public var scheduleNotFoundError: String { text("schedule.error.notFound") }
    public func scheduleTimeRange(_ start: String, _ end: String) -> String {
        format("schedule.timeRange", start, end)
    }
    public var weekdayMonday: String { text("weekday.monday") }
    public var weekdayTuesday: String { text("weekday.tuesday") }
    public var weekdayWednesday: String { text("weekday.wednesday") }
    public var weekdayThursday: String { text("weekday.thursday") }
    public var weekdayFriday: String { text("weekday.friday") }
    public var weekdaySaturday: String { text("weekday.saturday") }
    public var weekdaySunday: String { text("weekday.sunday") }
    public func homeOverdue(_ count: Int) -> String {
        String(format: text("home.overdue"), count)
    }
    public var focusTask: String { text("focus.task") }
    public var focusNoTask: String { text("focus.noTask") }
    public var focusMarkDone: String { text("focus.markDone") }
    public var focusTaskDone: String { text("focus.taskDone") }
    public var materialsDropHint: String { text("materials.dropHint") }
    public var materialsCopyPath: String { text("materials.copyPath") }
    public var materialsCopied: String { text("materials.copied") }
    public var settingsOpenFolder: String { text("settings.openFolder") }
    public var settingsExportBackup: String { text("settings.exportBackup") }
    public var settingsImportBackup: String { text("settings.importBackup") }
    public var settingsExportedBackup: String { text("settings.exportedBackup") }
    public var settingsImportConfirmTitle: String { text("settings.importConfirmTitle") }
    public var settingsImportConfirmMessage: String { text("settings.importConfirmMessage") }
    public func settingsImported(tasks: Int, classes: Int) -> String {
        String(format: text("settings.imported"), tasks, classes)
    }
    public func settingsImportFailed(_ detail: String) -> String { format("settings.importFailed", detail) }
    public var settingsImportCancelled: String { text("settings.importCancelled") }
    public var iosTitle: String { text("ios.title") }
    public var iosTabToday: String { text("ios.tab.today") }
    public var iosTabTasks: String { text("ios.tab.tasks") }
    public var iosTabTimetable: String { text("ios.tab.timetable") }
    public var iosTabMore: String { text("ios.tab.more") }
    public var iosAddTask: String { text("ios.addTask") }
    public var iosEditTask: String { text("ios.editTask") }
    public var iosNoTasks: String { text("ios.noTasks") }
    public var iosSync: String { text("ios.sync") }
    public var iosSyncHint: String { text("ios.syncHint") }
    public var iosExport: String { text("ios.export") }
    public var iosImport: String { text("ios.import") }
    public var iosImportConfirmTitle: String { text("ios.importConfirmTitle") }
    public var iosImportConfirmMessage: String { text("ios.importConfirmMessage") }
    public func iosStorageWarning(_ detail: String) -> String { format("ios.storageWarning", detail) }
    public var iosAbout: String { text("ios.about") }
    public var iosAboutText: String { text("ios.aboutText") }
    public var iosFocusOnMac: String { text("ios.focusOnMac") }
    public var settingsAppearance: String { text("settings.appearance") }
    public var settingsPalette: String { text("settings.palette") }
    public var appearanceSystem: String { text("settings.appearance.system") }
    public var appearanceLight: String { text("settings.appearance.light") }
    public var appearanceDark: String { text("settings.appearance.dark") }
    public var paletteBlue: String { text("settings.palette.blue") }
    public var paletteViolet: String { text("settings.palette.violet") }
    public var palettePink: String { text("settings.palette.pink") }
    public var paletteOrange: String { text("settings.palette.orange") }
    public var paletteGreen: String { text("settings.palette.green") }
    public var paletteGraphite: String { text("settings.palette.graphite") }

    public var moduleClipboard: String { text("module.clipboard") }
    public var settingsClipboardDesc: String { text("settings.module.clipboard.desc") }
    public var layoutDefault: String { text("layout.default") }
    public var settingsLayout: String { text("settings.layout") }
    public var settingsLayoutPosition: String { text("settings.layoutPosition") }
    public var settingsLayoutWidth: String { text("settings.layoutWidth") }
    public var layoutSidebarLeft: String { text("layout.sidebarLeft") }
    public var layoutSidebarRight: String { text("layout.sidebarRight") }
    public var layoutSidebarBottom: String { text("layout.sidebarBottom") }
    public var moduleWork: String { text("module.work") }
    public var settingsWorkDesc: String { text("settings.module.work.desc") }
    public var moduleDisplays: String { text("module.displays") }
    public var settingsDisplaysDesc: String { text("settings.module.displays.desc") }
    public var homeDisplaysDisabled: String { text("home.displaysDisabled") }
    public var displaysSubtitle: String { text("displays.subtitle") }
    public var displaysSaveTitle: String { text("displays.saveTitle") }
    public var displaysNamePlaceholder: String { text("displays.namePlaceholder") }
    public var displaysSave: String { text("displays.save") }
    public var displaysApply: String { text("displays.apply") }
    public var displaysApplied: String { text("displays.applied") }
    public var displaysSaved: String { text("displays.saved") }
    public var displaysDeleted: String { text("displays.deleted") }
    public var displaysEmptyTitle: String { text("displays.emptyTitle") }
    public var displaysEmptySubtitle: String { text("displays.emptySubtitle") }
    public var displaysDelete: String { text("displays.delete") }
    public var displaysCurrent: String { text("displays.current") }
    public var displaysNameRequired: String { text("displays.nameRequired") }
    public var displaysDuplicateName: String { text("displays.duplicateName") }
    public var displaysNoDisplays: String { text("displays.noDisplays") }
    public var displaysApplyNoMatch: String { text("displays.applyNoMatch") }
    public var displaysHint: String { text("displays.hint") }
    public func displaysApplyFailed(_ reason: String) -> String {
        String(format: text("displays.applyFailed"), reason)
    }
    public func displaysPlacements(_ count: Int) -> String {
        String(format: text("displays.placements"), String(count))
    }
    public var homeClipboardDisabled: String { text("home.clipboardDisabled") }
    public var homeClipboardSummary: String { text("home.clipboardSummary") }
    public var homeOpenClipboard: String { text("home.openClipboard") }
    public var homeClipboardOptIn: String { text("home.clipboardOptIn") }
    public var clipSubtitle: String { text("clip.subtitle") }
    public var clipOptInTitle: String { text("clip.optInTitle") }
    public var clipOptInSubtitle: String { text("clip.optInSubtitle") }
    public var clipEnable: String { text("clip.enable") }
    public var clipPaused: String { text("clip.paused") }
    public var clipPause: String { text("clip.pause") }
    public var clipResume: String { text("clip.resume") }
    public var clipSearch: String { text("clip.search") }
    public var clipEmptyTitle: String { text("clip.emptyTitle") }
    public var clipEmptySubtitle: String { text("clip.emptySubtitle") }
    public var clipNoResults: String { text("clip.noResults") }
    public var clipPin: String { text("clip.pin") }
    public var clipUnpin: String { text("clip.unpin") }
    public var clipCopy: String { text("clip.copy") }
    public var clipCopied: String { text("clip.copied") }
    public var clipDelete: String { text("clip.delete") }
    public var clipClearAll: String { text("clip.clearAll") }
    public var clipClearUnpinned: String { text("clip.clearUnpinned") }
    public var clipConfirmClear: String { text("clip.confirmClear") }
    public var clipConfirmClearMessage: String { text("clip.confirmClearMessage") }
    public var clipSkipSecrets: String { text("clip.skipSecrets") }
    public var clipMaxItems: String { text("clip.maxItems") }
    public var clipRetention: String { text("clip.retention") }
    public var clipSettings: String { text("clip.settings") }
    public var clipPrivacyNote: String { text("clip.privacyNote") }
    public var clipPinned: String { text("clip.pinned") }
    public var clipLocalOnly: String { text("clip.localOnly") }
    public var clipCharacters: String { text("clip.characters") }
    public var sidebarClipboardPause: String { text("sidebar.clipboardPause") }
    public var sidebarToday: String { text("sidebar.today") }
    public func homeClipboardSummary(_ count: Int) -> String {
        String(format: text("home.clipboardSummary"), String(count))
    }
    public func clipCharacters(_ count: Int) -> String {
        String(format: text("clip.characters"), String(count))
    }

    public func moduleDescription(_ module: AppModule) -> String {
        switch module {
        case .planner: return settingsPlannerDesc
        case .focus: return settingsFocusDesc
        case .notes: return settingsNotesDesc
        case .materials: return settingsMaterialsDesc
        case .work: return settingsWorkDesc
        case .displays: return settingsDisplaysDesc
        }
    }
}
