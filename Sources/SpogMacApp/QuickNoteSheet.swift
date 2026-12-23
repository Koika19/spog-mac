import SwiftUI
import SpogMacCore

/// Fast capture window for a quick note, available from anywhere with ⇧⌘N or ⌘K.
struct QuickNoteSheet: View {
    let language: AppLanguage
    let recent: [Note]
    let onSave: (String) -> String?
    let onOpenNote: (Note) -> Void
    let onDelete: (Note) -> Void
    let onClose: () -> Void

    @State private var text = ""
    @State private var status: String?
    @FocusState private var editorFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    private var trimmed: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.accentColor.opacity(0.14))
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Быстрая заметка", "Quick note"))
                        .font(.system(size: 16, weight: .bold))
                    Text(tr("Запиши мысль и сразу вернись к делам.", "Capture a thought and get right back to work."))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Text("⇧⌘N")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
            .padding(16)

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(tr("Что нужно запомнить?", "What do you want to remember?"))
                            .font(.system(size: 14))
                            .foregroundStyle(.tertiary)
                            .padding(.top, 10)
                            .padding(.leading, 7)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: $text)
                        .font(.system(size: 14))
                        .scrollContentBackground(.hidden)
                        .focused($editorFocused)
                        .frame(height: 128)
                        .padding(2)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.5), lineWidth: 0.75)
                        )
                }

                if let status {
                    Text(status)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                if !recent.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tr("Недавние быстрые заметки", "Recent quick notes").uppercased())
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.7)
                            .foregroundStyle(.secondary)
                        ForEach(recent) { note in
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(Color.accentColor.opacity(0.6))
                                    .frame(width: 4, height: 4)
                                Button {
                                    onOpenNote(note)
                                } label: {
                                    Text(note.body.replacingOccurrences(of: "\n", with: " "))
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)
                                .help(tr("Открыть заметку", "Open note"))
                                Button {
                                    onDelete(note)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 8.5, weight: .bold))
                                        .foregroundStyle(.tertiary)
                                        .frame(width: 18, height: 18)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .help(tr("Удалить", "Delete"))
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
            }
            .padding(16)

            Divider()

            HStack(spacing: 8) {
                Text(tr("⌘↩ — сохранить", "⌘↩ to save"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.tertiary)
                Spacer()
                Button(tr("Закрыть", "Close")) {
                    onClose()
                }
                .buttonStyle(SoftPillButtonStyle())
                .keyboardShortcut(.cancelAction)
                Button {
                    save()
                } label: {
                    Label(tr("Сохранить", "Save"), systemImage: "arrow.up")
                        .frame(minWidth: 92)
                }
                .buttonStyle(PrimaryPillButtonStyle(tint: .accentColor))
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(trimmed.isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .frame(width: 440)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            editorFocused = true
        }
    }

    private func save() {
        guard !trimmed.isEmpty else { return }
        if let error = onSave(trimmed) {
            status = error
        } else {
            text = ""
            status = tr("Сохранено", "Saved")
            editorFocused = true
        }
    }
}
