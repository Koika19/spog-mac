import SwiftUI
import UniformTypeIdentifiers
import SpogMacCore

/// Clears lingering drag highlights if a drag ends outside every tile.
private final class PanelDragCoordinator: ObservableObject {
    @Published var dragging: HomePanel?
    private var resetWork: DispatchWorkItem?

    func begin(_ panel: HomePanel) {
        dragging = panel
        scheduleReset()
    }

    func keepAlive() {
        guard dragging != nil else { return }
        scheduleReset()
    }

    func end() {
        resetWork?.cancel()
        resetWork = nil
        if dragging != nil { dragging = nil }
    }

    private func scheduleReset() {
        resetWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.dragging = nil
            self?.resetWork = nil
        }
        resetWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }
}

private struct ConditionalPanelDrag: ViewModifier {
    let enabled: Bool
    let panel: HomePanel
    let coordinator: PanelDragCoordinator
    let onHover: (Bool) -> Void

    func body(content: Content) -> some View {
        if enabled {
            content
                .onDrag {
                    coordinator.begin(panel)
                    return NSItemProvider(object: panel.rawValue as NSString)
                }
                .onHover(perform: onHover)
        } else {
            content.onHover(perform: onHover)
        }
    }
}

/// Lets the user reorder Home panels visually, like a tile board, and hide/restore them.
struct HomeCustomizeSheet: View {
    @Binding var layout: HomeLayoutSettings
    let language: AppLanguage
    var isAvailable: (HomePanel) -> Bool = { _ in true }
    let onChange: () -> Void
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var drag = PanelDragCoordinator()
    @State private var hovering: HomePanel?

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    private var visibleCount: Int {
        layout.visiblePanels.count
    }

    private var hiddenPanels: [HomePanel] {
        layout.order.filter { !layout.visiblePanels.contains($0) }
    }

    /// Visible panels that are actually shown on Home right now.
    private var previewPanels: [HomePanel] {
        layout.visiblePanels.filter(isAvailable)
    }

    private var hiddenByModulesCount: Int {
        layout.visiblePanels.filter { !isAvailable($0) }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    previewCard
                    visibleSection
                    if !hiddenPanels.isEmpty {
                        hiddenSection
                    }
                }
                .padding(16)
            }
            Divider()
            footer
        }
        .frame(width: 560, height: 700)
        .background(Color(nsColor: .windowBackgroundColor))
        .onDisappear { drag.end() }
    }

    // MARK: - Header & footer

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.accentColor.opacity(0.14))
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Панели главной", "Home panels"))
                    .font(.system(size: 16, weight: .bold))
                Text(tr("Перетаскивай плитки для порядка и жми −, чтобы скрыть. Видно: \(visibleCount) из \(layout.order.count).",
                        "Drag tiles to reorder and press − to hide. Shown: \(visibleCount) of \(layout.order.count)."))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button {
                mutate { $0.reset() }
            } label: {
                Label(tr("Сбросить", "Reset"), systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(SoftPillButtonStyle())
            .disabled(layout.isDefault)
            .opacity(layout.isDefault ? 0.5 : 1)
            Spacer()
            Text(tr("Перетаскивание меняет порядок", "Drag to reorder"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.tertiary)
            Button(tr("Готово", "Done")) {
                onClose()
            }
            .buttonStyle(PrimaryPillButtonStyle(tint: .accentColor))
            .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Live preview

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "eye.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(tr("Так будет выглядеть главная", "This is how Home will look"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text("\(previewPanels.count)/\(layout.order.count)")
                    .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            if previewPanels.isEmpty {
                Text(tr("На главной сейчас нечего показать — панели скрыты или их разделы выключены.",
                        "Nothing will show on Home — panels are hidden or their sections are turned off."))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 14)
            } else {
                VStack(spacing: 5) {
                    ForEach(Array(HomePanel.groupedRows(previewPanels).enumerated()), id: \.offset) { _, row in
                        previewRow(row)
                    }
                }
            }
            if hiddenByModulesCount > 0 {
                Text(tr("Ещё \(hiddenByModulesCount) скрыто из-за выключенных разделов.",
                        "\(hiddenByModulesCount) more hidden because their sections are off."))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.5), lineWidth: 0.75)
        )
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.86), value: layout)
    }

    private func previewRow(_ row: [HomePanel]) -> some View {
        GeometryReader { geo in
            let spacing: CGFloat = 5
            let total = max(row.reduce(0) { $0 + $1.widthWeight }, 1)
            let available = max(geo.size.width - spacing * CGFloat(max(row.count - 1, 0)), 40)
            HStack(spacing: spacing) {
                ForEach(row, id: \.self) { panel in
                    let width = available * CGFloat(panel.widthWeight) / CGFloat(total)
                    HStack(spacing: 4) {
                        Image(systemName: panel.iconName)
                            .font(.system(size: 8.5, weight: .semibold))
                        if width > 110 {
                            Text(panel.title(for: language))
                                .font(.system(size: 9.5, weight: .semibold))
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 6)
                    .frame(width: width, height: 22, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.accentColor.opacity(0.12))
                    )
                }
            }
        }
        .frame(height: 22)
    }

    // MARK: - Visible tiles

    private var visibleSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text(tr("Видимые панели", "Visible panels"))
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text(tr("перетащи плитку", "drag a tile"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            if layout.visiblePanels.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "rectangle.dashed")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(.tertiary)
                    Text(tr("Все панели скрыты. Верни нужные из блока ниже.", "All panels are hidden. Restore some from below."))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        .foregroundStyle(Color(nsColor: .separatorColor).opacity(0.5))
                )
            } else {
                VStack(spacing: 10) {
                    ForEach(Array(HomePanel.groupedRows(layout.visiblePanels).enumerated()), id: \.offset) { _, row in
                        tileRow(row)
                    }
                }
                .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.86), value: layout)
            }
        }
    }

    private func tileRow(_ row: [HomePanel]) -> some View {
        GeometryReader { geo in
            let spacing: CGFloat = 10
            let total = max(row.reduce(0) { $0 + $1.widthWeight }, 1)
            let available = max(geo.size.width - spacing * CGFloat(max(row.count - 1, 0)), 80)
            HStack(spacing: spacing) {
                ForEach(row, id: \.self) { panel in
                    let width = available * CGFloat(panel.widthWeight) / CGFloat(total)
                    tile(panel, isHidden: false)
                        .frame(width: width)
                }
            }
        }
        .frame(height: rowHeight(row))
    }

    private func rowHeight(_ row: [HomePanel]) -> CGFloat {
        row.count == 1 && row[0].widthWeight >= 3 ? 62 : 76
    }

    // MARK: - Hidden tiles

    private var hiddenSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text(tr("Скрытые", "Hidden"))
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(.secondary)
                Text("\(hiddenPanels.count)")
                    .font(.system(size: 10, weight: .bold).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Color.primary.opacity(0.07), in: Capsule())
                Spacer(minLength: 0)
                Text(tr("жми +, чтобы вернуть", "press + to restore"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(hiddenPanels, id: \.self) { panel in
                    tile(panel, isHidden: true)
                        .frame(minHeight: 58)
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.86), value: layout)
        }
    }

    // MARK: - Tiles

    private func tile(_ panel: HomePanel, isHidden: Bool) -> some View {
        let isDragging = drag.dragging == panel
        let isHovering = hovering == panel
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isHidden ? Color.primary.opacity(0.06) : Color.accentColor.opacity(0.16))
                    Image(systemName: panel.iconName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isHidden ? Color.secondary : Color.accentColor)
                }
                .frame(width: 28, height: 28)
                Spacer(minLength: 0)
                Button {
                    mutate { $0.setHidden(panel, !isHidden) }
                    if isHidden { drag.end() }
                } label: {
                    Image(systemName: isHidden ? "plus" : "minus")
                        .font(.system(size: 9.5, weight: .heavy))
                        .foregroundStyle(isHidden ? Color.accentColor : Color.primary.opacity(0.75))
                        .frame(width: 20, height: 20)
                        .background(
                            Circle()
                                .fill(isHidden ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.09))
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(PressScaleButtonStyle(scale: 0.88))
                .help(isHidden ? tr("Показать панель", "Show panel") : tr("Скрыть панель", "Hide panel"))
                .accessibilityLabel(isHidden ? tr("Показать панель", "Show panel") : tr("Скрыть панель", "Hide panel"))
            }
            Spacer(minLength: 0)
            Text(panel.title(for: language))
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(isHidden ? Color.secondary : Color.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            if !isHidden {
                HStack(spacing: 4) {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.tertiary)
                    Text(widthLabel(panel))
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(tileBackground(isHidden: isHidden, isHovering: isHovering))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    isHidden
                        ? Color(nsColor: .separatorColor).opacity(0.45)
                        : Color.accentColor.opacity(isHovering ? 0.45 : 0.22),
                    style: StrokeStyle(lineWidth: isHovering ? 1.2 : 0.9, dash: isHidden ? [4, 3] : [])
                )
        )
        .opacity(isDragging ? 0.35 : 1)
        .scaleEffect(isDragging ? 0.96 : (isHovering && !reduceMotion ? 1.015 : 1))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isHovering)
        .modifier(ConditionalPanelDrag(
            enabled: !isHidden,
            panel: panel,
            coordinator: drag,
            onHover: { hovering = $0 ? panel : (hovering == panel ? nil : hovering) }
        ))
        .onDrop(of: [.plainText], delegate: HomePanelDropDelegate(
            target: panel,
            coordinator: drag,
            layout: $layout,
            reduceMotion: reduceMotion,
            onChange: onChange
        ))
        .contextMenu {
            if !isHidden {
                Button {
                    mutate { $0.moveUp(panel) }
                } label: {
                    Label(tr("Раньше", "Move earlier"), systemImage: "arrow.up")
                }
                .disabled(layout.order.firstIndex(of: panel) == 0)
                Button {
                    mutate { $0.moveDown(panel) }
                } label: {
                    Label(tr("Позже", "Move later"), systemImage: "arrow.down")
                }
                .disabled(layout.order.lastIndex(of: panel) == layout.order.count - 1)
                Divider()
            }
            Button {
                mutate { $0.setHidden(panel, !isHidden) }
            } label: {
                Label(isHidden ? tr("Показать", "Show") : tr("Скрыть", "Hide"), systemImage: isHidden ? "plus" : "minus.circle")
            }
        }
        .accessibilityLabel(panel.title(for: language))
        .accessibilityHint(isHidden ? tr("Скрыта", "Hidden") : tr("Видна", "Visible"))
    }

    private func tileBackground(isHidden: Bool, isHovering: Bool) -> Color {
        if isHidden {
            return Color.primary.opacity(isHovering ? 0.055 : 0.025)
        }
        return Color.accentColor.opacity(isHovering ? 0.16 : 0.09)
    }

    private func widthLabel(_ panel: HomePanel) -> String {
        switch panel.widthWeight {
        case 3: return tr("вся строка", "full row")
        case 2: return tr("широкая", "wide")
        default: return tr("компактная", "compact")
        }
    }

    private func mutate(_ change: (inout HomeLayoutSettings) -> Void) {
        if reduceMotion {
            var copy = layout
            change(&copy)
            layout = copy
        } else {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                var copy = layout
                change(&copy)
                layout = copy
            }
        }
        onChange()
    }
}

private struct HomePanelDropDelegate: DropDelegate {
    let target: HomePanel
    let coordinator: PanelDragCoordinator
    @Binding var layout: HomeLayoutSettings
    let reduceMotion: Bool
    let onChange: () -> Void

    func dropEntered(info: DropInfo) {
        coordinator.keepAlive()
        guard let dragging = coordinator.dragging, dragging != target else { return }
        guard layout.canMove(dragging, over: target) else { return }
        var copy = layout
        copy.move(dragging, over: target)
        if reduceMotion {
            layout = copy
        } else {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                layout = copy
            }
        }
        onChange()
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        coordinator.keepAlive()
        return DropProposal(operation: coordinator.dragging == nil ? .forbidden : .move)
    }

    func dropExited(info: DropInfo) {
        coordinator.keepAlive()
    }

    func performDrop(info: DropInfo) -> Bool {
        guard coordinator.dragging != nil else { return false }
        coordinator.end()
        return true
    }
}
