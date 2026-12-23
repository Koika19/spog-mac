import SwiftUI
import AppKit
import SpogMacCore

struct PaletteItem: Identifiable {
    let id: String
    let icon: String
    let title: String
    let subtitle: String
    let category: String
    let action: () -> Void
}

/// Quick search across sections, tasks, notes, materials, work items and actions (⌘K).
struct CommandPaletteView: View {
    let language: AppLanguage
    let items: [PaletteItem]
    let onClose: () -> Void

    @State private var query = ""
    @State private var selection = 0
    @State private var didActivate = false
    @State private var keyMonitor: Any?
    @FocusState private var fieldFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    private var filtered: [PaletteItem] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return Array(items.prefix(60)) }
        let matches = items.filter { item in
            item.title.localizedCaseInsensitiveContains(needle)
                || item.subtitle.localizedCaseInsensitiveContains(needle)
                || item.category.localizedCaseInsensitiveContains(needle)
        }
        return Array(matches.prefix(60))
    }

    var body: some View {
        let results = filtered
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                TextField(tr("Поиск по разделам, задачам, заметкам…", "Search sections, tasks, notes…"), text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .focused($fieldFocused)
                    .onSubmit {
                        activate(results)
                    }
                if !query.isEmpty {
                    Button {
                        query = ""
                        fieldFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
                Text("esc")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)

            Divider()

            if results.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(.tertiary)
                    Text(tr("Ничего не найдено", "Nothing found"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(tr("Попробуй другое слово или название раздела.", "Try another word or a section name."))
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(results.enumerated()), id: \.element.id) { index, item in
                                row(item, selected: index == min(selection, results.count - 1))
                                    .id(item.id)
                                    .onHover { hovering in
                                        if hovering { selection = index }
                                    }
                            }
                        }
                        .padding(6)
                    }
                    .onChange(of: query) { _ in
                        selection = 0
                    }
                    .onChange(of: selection) { newValue in
                        guard newValue >= 0, newValue < results.count else { return }
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.12)) {
                            proxy.scrollTo(results[newValue].id, anchor: .center)
                        }
                    }
                }
            }

            Divider()

            HStack(spacing: 12) {
                hint("arrow.up", tr("выбор", "select"))
                hint("return", tr("открыть", "open"))
                hint("escape", tr("закрыть", "close"))
                Spacer()
                Text("\(results.count)")
                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.025))
        }
        .frame(width: 580, height: 460)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            DispatchQueue.main.async { fieldFocused = true }
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                handleKey(event, results: results)
            }
        }
        .onDisappear {
            if let keyMonitor {
                NSEvent.removeMonitor(keyMonitor)
            }
            keyMonitor = nil
        }
    }

    private func handleKey(_ event: NSEvent, results: [PaletteItem]) -> NSEvent? {
        // Let input methods finish composing text before handling navigation keys.
        if event.modifierFlags.contains(.command) { return event }
        switch event.keyCode {
        case 53: // escape
            onClose()
            return nil
        case 125: // down
            if !results.isEmpty {
                selection = min(selection + 1, results.count - 1)
            }
            return nil
        case 126: // up
            if !results.isEmpty {
                selection = max(selection - 1, 0)
            }
            return nil
        case 36, 76: // return / keypad enter
            activate(results)
            return nil
        default:
            return event
        }
    }

    private func activate(_ results: [PaletteItem]) {
        guard !didActivate, !results.isEmpty else { return }
        didActivate = true
        let index = min(max(selection, 0), results.count - 1)
        let item = results[index]
        onClose()
        DispatchQueue.main.async {
            item.action()
        }
    }

    private func row(_ item: PaletteItem, selected: Bool) -> some View {
        Button {
            if !didActivate {
                didActivate = true
                onClose()
                DispatchQueue.main.async { item.action() }
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: item.icon)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                    .frame(width: 22, height: 22)
                    .background(
                        (selected ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.05)),
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if !item.subtitle.isEmpty {
                        Text(item.subtitle)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 6)
                Text(item.category.uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary.opacity(0.8))
                if selected {
                    Image(systemName: "return")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.11) : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func hint(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 9.5, weight: .semibold))
            Text(text)
                .font(.system(size: 10))
        }
        .foregroundStyle(.tertiary)
    }
}
