import SpogMacCore
import SwiftUI

struct StudyDashboardCards: View {
    let planner: SemesterPlanner
    let schedule: ClassSchedule
    let language: AppLanguage
    let now: Date
    let onMarkDone: ((UUID) -> Void)?

    init(
        planner: SemesterPlanner,
        schedule: ClassSchedule,
        language: AppLanguage,
        now: Date,
        onMarkDone: ((UUID) -> Void)? = nil
    ) {
        self.planner = planner
        self.schedule = schedule
        self.language = language
        self.now = now
        self.onMarkDone = onMarkDone
    }

    private let calendar = Calendar.current

    private var today: Date { calendar.startOfDay(for: now) }

    var body: some View {
        let upcoming = planner.tasks
            .filter { $0.status != .done && $0.dueDate >= today }
            .sorted { $0.dueDate < $1.dueDate }

        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 250), spacing: 16, alignment: .top)],
            alignment: .leading,
            spacing: 16
        ) {
            weekTimeline
            tomorrowClasses
            freeTime
            examCountdown(upcoming)
            courseDeadlines(upcoming)
            kindDeadlines(upcoming)
            taskStatuses
            overdueTasks
        }
    }

    private var weekTimeline: some View {
        card(localized("Неделя по дням", "Week at a glance"), icon: "calendar") {
            ForEach(0..<7) { offset in
                if let day = calendar.date(byAdding: .day, value: offset, to: today) {
                    let weekday = Weekday.today(calendar: calendar, date: day)
                    let classes = schedule.meetings(for: weekday).count
                    let deadlines = planner.tasks(on: day, calendar: calendar).count
                    row(
                        offset == 0 ? localized("Сегодня", "Today") : weekday.displayTitle(for: language),
                        localized(
                            "Пар: \(classes) · дел: \(deadlines)", "Classes: \(classes) · tasks: \(deadlines)")
                    )
                }
            }
        }
    }

    private var tomorrowClasses: some View {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let meetings = schedule.meetings(on: tomorrow, calendar: calendar)
            .sorted { $0.startMinutes < $1.startMinutes }

        return card(localized("Пары завтра", "Tomorrow’s classes"), icon: "calendar.badge.clock") {
            if meetings.isEmpty {
                description(localized("Завтра пар нет.", "No classes tomorrow."))
            }
            ForEach(meetings) { meeting in
                VStack(alignment: .leading, spacing: 2) {
                    row(meeting.course, timeRange(meeting.startMinutes, meeting.endMinutes))
                    if !meeting.room.isEmpty {
                        description(meeting.room)
                    }
                }
            }
        }
    }

    private var freeTime: some View {
        let meetings = schedule.meetings(on: today, calendar: calendar)
            .sorted { $0.startMinutes < $1.startMinutes }
        let minutesNow =
            calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        var windows: [String] = []
        var previousEnd = meetings.first?.endMinutes ?? 0

        for meeting in meetings.dropFirst() {
            let start = max(minutesNow, previousEnd)
            if start < meeting.startMinutes {
                windows.append(timeRange(start, meeting.startMinutes))
            }
            previousEnd = max(previousEnd, meeting.endMinutes)
        }

        return card(localized("Свободные окна сегодня", "Free time today"), icon: "hourglass") {
            if windows.isEmpty {
                description(localized("Свободных окон между парами нет.", "No free time between classes."))
            } else {
                description(localized("Между парами", "Between classes"))
                ForEach(windows, id: \.self) { window in
                    Text(window)
                        .font(.subheadline.monospacedDigit())
                }
            }
        }
    }

    private func examCountdown(_ upcoming: [StudyTask]) -> some View {
        card(localized("Дней до экзамена", "Days to exam"), icon: "graduationcap") {
            if let exam = upcoming.first(where: { $0.kind == .exam }) {
                let examDay = calendar.startOfDay(for: exam.dueDate)
                let days = calendar.dateComponents([.day], from: today, to: examDay).day ?? 0
                row(exam.course, days == 0 ? localized("Сегодня", "Today") : "\(days)")
                description(exam.title)
                description(dateLabel(exam.dueDate))
            } else {
                description(localized("Экзаменов впереди нет.", "No upcoming exams."))
            }
        }
    }

    private func courseDeadlines(_ upcoming: [StudyTask]) -> some View {
        let byCourse = Dictionary(grouping: upcoming, by: \.course)
        let courses = Set(planner.courses).union(byCourse.keys)
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }

        return card(localized("Дедлайны по предметам", "Deadlines by course"), icon: "books.vertical") {
            if courses.isEmpty {
                description(localized("Добавь предметы и задания.", "Add courses and tasks."))
            }
            ForEach(courses, id: \.self) { course in
                let tasks = byCourse[course] ?? []
                row(course, "\(tasks.count)")
                if let first = tasks.first {
                    description("\(first.title) · \(dateLabel(first.dueDate))")
                }
            }
        }
    }

    private func kindDeadlines(_ upcoming: [StudyTask]) -> some View {
        card(localized("Дедлайны по типам", "Deadlines by type"), icon: "list.bullet") {
            ForEach(AssessmentKind.allCases, id: \.self) { kind in
                let tasks = upcoming.filter { $0.kind == kind }
                row(kind.displayTitle(for: language), "\(tasks.count)")
                if let first = tasks.first {
                    description("\(first.course) · \(dateLabel(first.dueDate))")
                }
            }
        }
    }

    private var taskStatuses: some View {
        card(localized("Статусы заданий", "Task statuses"), icon: "checklist") {
            ForEach(TaskStatus.allCases, id: \.self) { status in
                let count = planner.tasks.filter { $0.status == status }.count
                row(status.displayTitle(for: language), "\(count)")
            }
        }
    }

    private var overdueTasks: some View {
        let tasks = planner.overdueTasks(from: now, calendar: calendar)

        return card(localized("Просрочено", "Overdue"), icon: "exclamationmark.circle") {
            if tasks.isEmpty {
                description(localized("Просроченных заданий нет.", "No overdue tasks."))
            }
            ForEach(tasks) { task in
                VStack(alignment: .leading, spacing: 4) {
                    row(task.title, dateLabel(task.dueDate))
                    description(task.course)
                    if let onMarkDone {
                        Button(localized("Отметить готовым", "Mark done")) {
                            onMarkDone(task.id)
                        }
                        .buttonStyle(SoftPillButtonStyle())
                        .accessibilityLabel(localized("Отметить готовым: \(task.title)", "Mark done: \(task.title)"))
                    }
                }
            }
        }
    }

    private func card<Content: View>(
        _ title: String, icon: String, @ViewBuilder content: () -> Content
    )
        -> some View
    {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
                Text(title)
                    .accessibilityAddTraits(.isHeader)
            }
            .font(.headline)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .glassCard(padding: 16)
    }

    private func row(_ title: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .fontWeight(.medium)
            Spacer(minLength: 4)
            Text(detail)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }

    private func description(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }

    private func dateLabel(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle.dateTime.month(.abbreviated).day().locale(
                Locale(identifier: language.rawValue)))
    }

    private func timeRange(_ start: Int, _ end: Int) -> String {
        "\(clockTime(start))–\(clockTime(end))"
    }

    private func clockTime(_ minutes: Int) -> String {
        String(format: "%02d:%02d", minutes / 60, minutes % 60)
    }

    private func localized(_ russian: String, _ english: String) -> String {
        language == .ru ? russian : english
    }
}
