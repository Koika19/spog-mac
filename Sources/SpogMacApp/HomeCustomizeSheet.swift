import SwiftUI
import SpogMacCore

/// Lets the user reorder Home panels and hide the ones they do not need.
struct HomeCustomizeSheet: View {
    @Binding var layout: HomeLayoutSettings
    let language: AppLanguage
    let onChange: () -> Void
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    private var visibleCount: Int {
        layout.visiblePanels.count
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.accentColor.opacity(0.14))
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Панели главной", "Home panels"))
                        .font(.system(size: 16, weight: .bold))
                    Text(tr("Меняй порядок стрелками и скрывай ненужные панели. Видно: \(visibleCount) из \(layout.order.count).",
                            "Reorder with the arrows and hide panels you do not need. Shown: \(visibleCount) of \(layout.order.count)."))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(18)

            Divider()

            ScrollView {
                VStack(spacing: 6) {
                    ForEach(layout.order, id: \.self) { panel in
                        row(panel)
                    }
                }
                .padding(14)
            }

            Divider()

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
                Button(tr("Готово", "Done")) {
                    onClose()
                }
                .buttonStyle(PrimaryPillButtonStyle(tint: .accentColor))
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .frame(width: 480, height: 580)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func row(_ panel: HomePanel) -> some View {
        let isHidden = layout.hidden.contains(panel)
        let index = layout.order.firstIndex(of: panel) ?? 0
        let isFirst = index == 0
        let isLast = index == layout.order.count - 1
        return HStack(spacing: 10) {
            Image(systemName: panel.iconName)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(isHidden ? Color.secondary : Color.accentColor)
                .frame(width: 28, height: 28)
                .background(
                    (isHidden ? Color.primary.opacity(0.05) : Color.accentColor.opacity(0.11)),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
            VStack(alignment: .leading, spacing: 1) {
                Text(panel.title(for: language))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isHidden ? Color.secondary : Color.primary)
                    .strikethrough(isHidden, color: Color.secondary)
                Text(panelSubtitle(panel, isHidden: isHidden))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 6)
            iconButton("chevron.up", help: tr("Выше", "Move up"), disabled: isFirst) {
                mutate { $0.moveUp(panel) }
            }
            iconButton("chevron.down", help: tr("Ниже", "Move down"), disabled: isLast) {
                mutate { $0.moveDown(panel) }
            }
            iconButton(
                isHidden ? "eye.slash" : "eye",
                help: isHidden ? tr("Показать", "Show") : tr("Скрыть", "Hide"),
                disabled: false,
                tint: isHidden ? .secondary : .accentColor
            ) {
                mutate { $0.toggleHidden(panel) }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isHidden ? Color.primary.opacity(0.02) : Color.primary.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(
                    isHidden ? Color(nsColor: .separatorColor).opacity(0.35) : Color(nsColor: .separatorColor).opacity(0.5),
                    lineWidth: 0.75
                )
        )
        .opacity(isHidden ? 0.72 : 1)
    }

    private func panelSubtitle(_ panel: HomePanel, isHidden: Bool) -> String {
        let width: String
        switch panel.widthWeight {
        case 3: width = tr("во всю ширину", "full width")
        case 2: width = tr("широкая", "wide")
        default: width = tr("компактная", "compact")
        }
        return "\(width) · \(panel.widthWeight == 3 ? tr("строка", "row") : tr("колонки", "columns")) · \(isHidden ? tr("скрыта", "hidden") : tr("видна", "shown"))"
    }

    private func iconButton(
        _ icon: String,
        help: String,
        disabled: Bool,
        tint: Color = .primary,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(disabled ? tint.opacity(0.3) : tint)
                .frame(width: 26, height: 26)
                .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.9))
        .disabled(disabled)
        .help(help)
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
