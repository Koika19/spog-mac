import Foundation
#if canImport(SwiftUI)
import SwiftUI
import SpogMacCore

/// Teacher workspace: groups (e.g. "ИС-21") and the assignments given to them.
/// Everything is local and saved to `teachers.json`; no network calls.
struct TeachersPanel: View {
    @Binding var journal: TeacherJournal
    let language: AppLanguage
    let accent: Color
    let onSave: (TeacherJournal) -> String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedGroupID: UUID?
    @State private var showGroupForm = false
    @State private var editingGroupID: UUID?
    @State private var groupNumber = ""
    @State private var groupSubject = ""
    @State private var groupNote = ""
    @State private var pendingGroupDeletion: TeacherGroup?
    @State private var showAssignmentForm = false
    @State private var editingAssignmentID: UUID?
    @State private var assignmentTitle = ""
    @State private var assignmentKind: AssignmentKind = .homework
    @State private var assignmentDetails = ""
    @State private var assignmentHasDueDate = true
    @State private var assignmentDueDate = Date().addingTimeInterval(7 * 24 * 3600)
    @State private var assignmentPoints = 100
    @State private var assignmentPublished = true
    @State private var pendingAssignmentDeletion: TeacherAssignment?
    @State private var message: String?
    @State private var messageIsError = false

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    private var locale: Locale {
        Locale(identifier: language == .ru ? "ru_RU" : "en_US")
    }

    private var listAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.2)
    }

    private var selectedGroup: TeacherGroup? {
        guard let selectedGroupID else { return journal.groups.first }
        return journal.group(id: selectedGroupID) ?? journal.groups.first
    }

    private var groupAssignments: [TeacherAssignment] {
        guard let group = selectedGroup else { return [] }
        return journal.assignments(for: group.id)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if let message {
                    banner(message)
                }
                statsRow
                groupsSection
                if let group = selectedGroup {
                    assignmentsSection(for: group)
                } else {
                    emptyGroupsCard
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 42)
            .padding(.bottom, 32)
            .frame(maxWidth: 960, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear {
            if selectedGroupID == nil {
                selectedGroupID = journal.groups.first?.id
            }
        }
        .onChange(of: journal.groups.map(\.id)) { ids in
            if let selectedGroupID, !ids.contains(selectedGroupID) {
                self.selectedGroupID = ids.first
            } else if selectedGroupID == nil {
                selectedGroupID = ids.first
            }
        }
        .alert(
            tr("Удалить группу?", "Delete group?"),
            isPresented: Binding(
                get: { pendingGroupDeletion != nil },
                set: { if !$0 { pendingGroupDeletion = nil } }
            ),
            presenting: pendingGroupDeletion
        ) { group in
            Button(tr("Удалить", "Delete"), role: .destructive) {
                deleteGroup(group)
            }
            Button(tr("Отмена", "Cancel"), role: .cancel) {}
        } message: { group in
            Text(tr(
                "Группа «\(group.number)» и все её задания будут удалены.",
                "Group “\(group.number)” and all its assignments will be removed."
            ))
        }
        .alert(
            tr("Удалить задание?", "Delete assignment?"),
            isPresented: Binding(
                get: { pendingAssignmentDeletion != nil },
                set: { if !$0 { pendingAssignmentDeletion = nil } }
            ),
            presenting: pendingAssignmentDeletion
        ) { assignment in
            Button(tr("Удалить", "Delete"), role: .destructive) {
                deleteAssignment(assignment)
            }
            Button(tr("Отмена", "Cancel"), role: .cancel) {}
        } message: { assignment in
            Text(tr(
                "Задание «\(assignment.title)» будет удалено.",
                "Assignment “\(assignment.title)” will be removed."
            ))
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(tr("Преподавателям", "For teachers"))
                .font(.system(size: 25, weight: .bold))
            Text(tr(
                "Группы и задания: что выдано, когда сдать и сколько баллов. Данные хранятся только на этом Mac.",
                "Groups and assignments: what is issued, when it is due and how many points it is worth. Stored on this Mac only."
            ))
            .font(.system(size: 13.5))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func banner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: messageIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
            Text(text)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(messageIsError ? SpogTheme.danger : Color.secondary)
        .glassCard(padding: 10, radius: 12)
        .transition(.opacity)
    }

    // MARK: Stats

    private var statsRow: some View {
        HStack(spacing: 12) {
            statCard(
                icon: "person.2.fill",
                tint: accent,
                title: tr("Группы", "Groups"),
                value: "\(journal.groups.count)"
            )
            statCard(
                icon: "paperplane.fill",
                tint: SpogTheme.positive,
                title: tr("Выдано", "Issued"),
                value: "\(journal.publishedCount)"
            )
            let overdue = journal.overdueCount()
            statCard(
                icon: overdue > 0 ? "clock.badge.exclamationmark.fill" : "tray.full.fill",
                tint: overdue > 0 ? SpogTheme.warning : .secondary,
                title: tr("Черновики", "Drafts"),
                value: "\(journal.draftCount)" + (overdue > 0 ? " · \(overdue) " + tr("просрочено", "overdue") : "")
            )
        }
    }

    private func statCard(icon: String, tint: Color, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            IconTile(systemImage: icon, tint: tint, size: 36, cornerRadius: 11)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 17, weight: .bold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .glassCard(padding: 12, radius: 14)
    }

    // MARK: Groups

    private var groupsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(tr("Группы", "Groups"))
                    .font(.system(size: 14, weight: .semibold))
                Spacer(minLength: 0)
                Button {
                    beginGroupEdit(nil)
                } label: {
                    Label(tr("Новая группа", "New group"), systemImage: "plus")
                }
                .buttonStyle(PrimaryPillButtonStyle(tint: accent))
            }

            if showGroupForm {
                groupForm
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if journal.groups.isEmpty && !showGroupForm {
                Text(tr(
                    "Добавь первую группу — например, «ИС-21» — и укажи предмет.",
                    "Add the first group — for example “CS-21” — and its subject."
                ))
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)
            } else if !journal.groups.isEmpty {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 210), spacing: 10)],
                    alignment: .leading,
                    spacing: 10
                ) {
                    ForEach(journal.groups) { group in
                        groupCard(group)
                            .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    }
                }
                .animation(listAnimation, value: journal.groups.map(\.id))
            }
        }
        .glassCard(padding: 16, radius: 16)
    }

    private func groupCard(_ group: TeacherGroup) -> some View {
        let selected = selectedGroup?.id == group.id
        let count = journal.assignments.filter { $0.groupID == group.id }.count
        return Button {
            selectedGroupID = group.id
            showAssignmentForm = false
            editingAssignmentID = nil
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(group.number)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(selected ? accent : Color.primary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("\(count)")
                        .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                        .foregroundStyle(selected ? accent : Color.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background((selected ? accent : Color.secondary).opacity(0.12), in: Capsule())
                }
                if !group.subject.isEmpty {
                    Text(group.subject)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if !group.note.isEmpty {
                    Text(group.note)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected ? accent.opacity(0.12) : Color.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(selected ? accent.opacity(0.45) : Color.clear, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .contextMenu {
            Button {
                beginGroupEdit(group)
            } label: {
                Label(tr("Изменить", "Edit"), systemImage: "pencil")
            }
            Button(role: .destructive) {
                pendingGroupDeletion = group
            } label: {
                Label(tr("Удалить", "Delete"), systemImage: "trash")
            }
        }
        .overlay(alignment: .topTrailing) {
            if selected {
                HStack(spacing: 2) {
                    smallIconButton("pencil", help: tr("Изменить группу", "Edit group")) {
                        beginGroupEdit(group)
                    }
                    smallIconButton("trash", help: tr("Удалить группу", "Delete group")) {
                        pendingGroupDeletion = group
                    }
                }
                .padding(6)
            }
        }
    }

    private var groupForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(editingGroupID == nil ? tr("Новая группа", "New group") : tr("Изменить группу", "Edit group"))
                .font(.system(size: 12.5, weight: .semibold))
            HStack(spacing: 8) {
                TextField(tr("Номер группы, например ИС-21", "Group number, e.g. CS-21"), text: $groupNumber)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                TextField(tr("Предмет", "Subject"), text: $groupSubject)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
            TextField(tr("Заметка (необязательно)", "Note (optional)"), text: $groupNote)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button(tr("Отмена", "Cancel")) {
                    resetGroupForm()
                }
                .buttonStyle(SoftPillButtonStyle())
                Button(editingGroupID == nil ? tr("Добавить", "Add") : tr("Сохранить", "Save")) {
                    saveGroup()
                }
                .buttonStyle(PrimaryPillButtonStyle(tint: accent))
                .disabled(groupNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(14)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(accent.opacity(0.25), lineWidth: 1)
        )
    }

    private func beginGroupEdit(_ group: TeacherGroup?) {
        editingGroupID = group?.id
        groupNumber = group?.number ?? ""
        groupSubject = group?.subject ?? ""
        groupNote = group?.note ?? ""
        withAnimation(listAnimation) { showGroupForm = true }
    }

    private func resetGroupForm() {
        editingGroupID = nil
        groupNumber = ""
        groupSubject = ""
        groupNote = ""
        withAnimation(listAnimation) { showGroupForm = false }
    }

    private func saveGroup() {
        let trimmed = groupNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var updated = journal
        if let editingGroupID {
            guard updated.updateGroup(id: editingGroupID, number: trimmed, subject: groupSubject, note: groupNote) else {
                showMessage(tr("Не удалось сохранить группу.", "Could not save the group."), isError: true)
                return
            }
            selectedGroupID = editingGroupID
        } else if let created = updated.addGroup(number: trimmed, subject: groupSubject, note: groupNote) {
            selectedGroupID = created.id
        } else {
            showMessage(tr("Не удалось добавить группу: проверь номер.", "Could not add the group: check the number."), isError: true)
            return
        }
        guard commit(updated) else { return }
        resetGroupForm()
        showMessage(tr("Группа сохранена.", "Group saved."), isError: false)
    }

    private func deleteGroup(_ group: TeacherGroup) {
        var updated = journal
        _ = updated.removeGroup(id: group.id)
        guard commit(updated) else { return }
        if selectedGroupID == group.id {
            selectedGroupID = updated.groups.first?.id
        }
        pendingGroupDeletion = nil
        showMessage(tr("Группа «\(group.number)» удалена.", "Group “\(group.number)” deleted."), isError: false)
    }

    private var emptyGroupsCard: some View {
        VStack(spacing: 10) {
            IconTile(systemImage: "person.2.fill", tint: accent, size: 46, cornerRadius: 14)
            Text(tr("Пока нет групп", "No groups yet"))
                .font(.system(size: 15, weight: .semibold))
            Text(tr(
                "Добавь группу выше, чтобы вести её задания и дедлайны.",
                "Add a group above to track its assignments and deadlines."
            ))
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .glassCard(padding: 22, radius: 18)
    }

    // MARK: Assignments

    private func assignmentsSection(for group: TeacherGroup) -> some View {
        let items = groupAssignments
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Задания группы \(group.number)", "Assignments for \(group.number)"))
                        .font(.system(size: 14, weight: .semibold))
                    if !group.subject.isEmpty {
                        Text(group.subject)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                Button {
                    beginAssignmentEdit(nil)
                } label: {
                    Label(tr("Добавить задание", "Add assignment"), systemImage: "plus")
                }
                .buttonStyle(PrimaryPillButtonStyle(tint: accent))
            }

            if showAssignmentForm {
                assignmentForm(for: group)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if items.isEmpty && !showAssignmentForm {
                VStack(spacing: 8) {
                    IconTile(systemImage: "checklist", tint: accent, size: 40, cornerRadius: 12)
                    Text(tr("У этой группы пока нет заданий", "This group has no assignments yet"))
                        .font(.system(size: 13.5, weight: .semibold))
                    Text(tr(
                        "Нажми «Добавить задание»: название, тип, срок и баллы.",
                        "Press “Add assignment”: title, type, due date and points."
                    ))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            } else {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(items) { assignment in
                        assignmentCard(assignment)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .animation(listAnimation, value: items.map(\.id))
            }
        }
        .glassCard(padding: 16, radius: 16)
    }

    private func assignmentForm(for group: TeacherGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(editingAssignmentID == nil ? tr("Новое задание", "New assignment") : tr("Изменить задание", "Edit assignment"))
                .font(.system(size: 12.5, weight: .semibold))

            TextField(tr("Название задания", "Assignment title"), text: $assignmentTitle)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            HStack(spacing: 10) {
                Menu {
                    ForEach(AssignmentKind.allCases) { kind in
                        Button {
                            assignmentKind = kind
                        } label: {
                            if assignmentKind == kind {
                                Label(kind.displayTitle(for: language), systemImage: "checkmark")
                            } else {
                                Text(kind.displayTitle(for: language))
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: assignmentKind.symbolName)
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(assignmentKind.displayTitle(for: language))
                            .font(.system(size: 12, weight: .semibold))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                HStack(spacing: 5) {
                    Text(tr("Баллы", "Points"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    TextField("100", value: $assignmentPoints, format: .number)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .frame(width: 44)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 5)
                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .onChange(of: assignmentPoints) { value in
                            assignmentPoints = min(max(value, 0), TeacherAssignment.maxPointsLimit)
                        }
                }

                Spacer(minLength: 0)

                Toggle(isOn: $assignmentPublished) {
                    Text(assignmentPublished ? tr("Выдано", "Issued") : tr("Черновик", "Draft"))
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                .fixedSize()
            }

            HStack(spacing: 8) {
                Toggle(isOn: $assignmentHasDueDate) {
                    Text(tr("Срок сдачи", "Due date"))
                        .font(.system(size: 11.5, weight: .medium))
                }
                .toggleStyle(.checkbox)
                .controlSize(.small)
                .fixedSize()
                if assignmentHasDueDate {
                    DatePicker("", selection: $assignmentDueDate, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .environment(\.locale, locale)
                }
                Spacer(minLength: 0)
            }

            TextEditor(text: $assignmentDetails)
                .font(.system(size: 12.5))
                .scrollContentBackground(.hidden)
                .padding(6)
                .frame(minHeight: 58, maxHeight: 110)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if assignmentDetails.isEmpty {
                        Text(tr("Что нужно сделать (необязательно)", "What to do (optional)"))
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 9)
                            .allowsHitTesting(false)
                    }
                }

            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button(tr("Отмена", "Cancel")) {
                    resetAssignmentForm()
                }
                .buttonStyle(SoftPillButtonStyle())
                Button(editingAssignmentID == nil ? tr("Добавить", "Add") : tr("Сохранить", "Save")) {
                    saveAssignment(for: group)
                }
                .buttonStyle(PrimaryPillButtonStyle(tint: accent))
                .disabled(assignmentTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(14)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(accent.opacity(0.25), lineWidth: 1)
        )
    }

    private func assignmentCard(_ assignment: TeacherAssignment) -> some View {
        let overdue = assignment.isPublished && (assignment.dueDate.map { $0 < Date() } ?? false)
        let tint = assignment.isPublished ? accent : Color.secondary
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                IconTile(systemImage: assignment.kind.symbolName, tint: tint, size: 34, cornerRadius: 10)
                VStack(alignment: .leading, spacing: 4) {
                    Text(assignment.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(assignment.isPublished ? Color.primary : Color.primary.opacity(0.72))
                    HStack(spacing: 5) {
                        TagChip(text: assignment.kind.displayTitle(for: language), systemImage: assignment.kind.symbolName, color: tint)
                        if let due = assignment.dueDate {
                            TagChip(
                                text: dueText(due),
                                systemImage: "calendar",
                                color: overdue ? SpogTheme.danger : (assignment.isPublished ? accent : .secondary)
                            )
                        } else {
                            TagChip(text: tr("Без срока", "No due date"), systemImage: "calendar", color: .secondary)
                        }
                        if assignment.maxPoints > 0 {
                            TagChip(text: "\(assignment.maxPoints) " + tr("б.", "pts"), systemImage: "star.fill", color: SpogTheme.warning)
                        }
                        if !assignment.isPublished {
                            TagChip(text: tr("Черновик", "Draft"), systemImage: "pencil", color: .secondary)
                        }
                    }
                }
                Spacer(minLength: 6)
                HStack(spacing: 4) {
                    smallIconButton("pencil", help: tr("Изменить задание", "Edit assignment")) {
                        beginAssignmentEdit(assignment)
                    }
                    smallIconButton("trash", help: tr("Удалить задание", "Delete assignment")) {
                        pendingAssignmentDeletion = assignment
                    }
                }
            }
            if !assignment.details.isEmpty {
                Text(assignment.details)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 44)
            }
            HStack(spacing: 6) {
                Spacer(minLength: 0)
                Button {
                    togglePublished(assignment)
                } label: {
                    Label(
                        assignment.isPublished ? tr("Вернуть в черновик", "Move to draft") : tr("Выдать группе", "Issue to group"),
                        systemImage: assignment.isPublished ? "arrow.uturn.backward" : "paperplane.fill"
                    )
                    .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(SoftPillButtonStyle())
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(overdue ? SpogTheme.danger.opacity(0.25) : Color.clear, lineWidth: 1)
        )
    }

    private func dueText(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle()
                .day()
                .month(.abbreviated)
                .hour()
                .minute()
                .locale(locale)
        )
    }

    private func beginAssignmentEdit(_ assignment: TeacherAssignment?) {
        editingAssignmentID = assignment?.id
        assignmentTitle = assignment?.title ?? ""
        assignmentKind = assignment?.kind ?? .homework
        assignmentDetails = assignment?.details ?? ""
        if let due = assignment?.dueDate {
            assignmentHasDueDate = true
            assignmentDueDate = due
        } else {
            assignmentHasDueDate = assignment == nil
            assignmentDueDate = Date().addingTimeInterval(7 * 24 * 3600)
        }
        assignmentPoints = assignment?.maxPoints ?? 100
        assignmentPublished = assignment?.isPublished ?? true
        withAnimation(listAnimation) { showAssignmentForm = true }
    }

    private func resetAssignmentForm() {
        editingAssignmentID = nil
        assignmentTitle = ""
        assignmentKind = .homework
        assignmentDetails = ""
        assignmentHasDueDate = true
        assignmentDueDate = Date().addingTimeInterval(7 * 24 * 3600)
        assignmentPoints = 100
        assignmentPublished = true
        withAnimation(listAnimation) { showAssignmentForm = false }
    }

    private func saveAssignment(for group: TeacherGroup) {
        let title = assignmentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        var updated = journal
        if let editingAssignmentID,
           let existing = updated.assignments.first(where: { $0.id == editingAssignmentID }) {
            var candidate = existing
            candidate.title = title
            candidate.kind = assignmentKind
            candidate.details = assignmentDetails
            candidate.dueDate = assignmentHasDueDate ? assignmentDueDate : nil
            candidate.maxPoints = assignmentPoints
            candidate.isPublished = assignmentPublished
            guard updated.updateAssignment(candidate) else {
                showMessage(tr("Не удалось сохранить задание.", "Could not save the assignment."), isError: true)
                return
            }
        } else {
            guard updated.addAssignment(
                groupID: group.id,
                title: title,
                kind: assignmentKind,
                details: assignmentDetails,
                dueDate: assignmentHasDueDate ? assignmentDueDate : nil,
                maxPoints: assignmentPoints,
                isPublished: assignmentPublished
            ) != nil else {
                showMessage(tr("Не удалось добавить задание.", "Could not add the assignment."), isError: true)
                return
            }
        }
        guard commit(updated) else { return }
        resetAssignmentForm()
        showMessage(tr("Задание сохранено.", "Assignment saved."), isError: false)
    }

    private func togglePublished(_ assignment: TeacherAssignment) {
        var updated = journal
        _ = updated.setPublished(id: assignment.id, published: !assignment.isPublished)
        guard commit(updated) else { return }
    }

    private func deleteAssignment(_ assignment: TeacherAssignment) {
        var updated = journal
        _ = updated.removeAssignment(id: assignment.id)
        guard commit(updated) else { return }
        pendingAssignmentDeletion = nil
        if editingAssignmentID == assignment.id {
            resetAssignmentForm()
        }
        showMessage(tr("Задание удалено.", "Assignment deleted."), isError: false)
    }

    // MARK: Helpers

    @discardableResult
    private func commit(_ updated: TeacherJournal) -> Bool {
        if let error = onSave(updated) {
            showMessage(error, isError: true)
            return false
        }
        journal = updated
        return true
    }

    private func showMessage(_ text: String, isError: Bool) {
        messageIsError = isError
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            message = text
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
            Task { @MainActor in
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                    if message == text { message = nil }
                }
            }
        }
    }

    private func smallIconButton(_ icon: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .background(Color.primary.opacity(0.06), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .help(help)
        .accessibilityLabel(help)
    }
}
#endif
