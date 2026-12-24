import SwiftUI
import AppKit
import SpogMacCore

// MARK: - Cards

private struct GlassCardModifier: ViewModifier {
    let padding: CGFloat
    let radius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let r = min(radius, 10)
        return content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            }
            .overlay {
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .strokeBorder(
                        Color(nsColor: .separatorColor).opacity(colorScheme == .dark ? 0.55 : 0.5),
                        lineWidth: 0.75
                    )
            }
    }
}

extension View {
    func glassCard(padding: CGFloat = 18, radius: CGFloat = 18) -> some View {
        modifier(GlassCardModifier(padding: padding, radius: radius))
    }

    func hoverLift() -> some View {
        modifier(HoverLiftModifier())
    }
}

private struct HoverLiftModifier: ViewModifier {
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(hovering && !reduceMotion ? 1.012 : 1)
            .offset(y: hovering && !reduceMotion ? -2 : 0)
            .shadow(
                color: Color.black.opacity(hovering ? 0.10 : 0),
                radius: hovering ? 10 : 0,
                x: 0,
                y: hovering ? 5 : 0
            )
            .animation(.spring(response: 0.28, dampingFraction: 0.8), value: hovering)
            .onHover { hovering = $0 }
    }
}

struct PressScaleButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.93

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct HoverScaleModifier: ViewModifier {
    var scale: CGFloat = 1.02
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(hovering && !reduceMotion ? scale : 1)
            .animation(.easeOut(duration: 0.14), value: hovering)
            .onHover { hovering = $0 }
    }
}

extension View {
    func hoverScale(_ scale: CGFloat = 1.02) -> some View {
        modifier(HoverScaleModifier(scale: scale))
    }
}

// MARK: - Buttons

struct PrimaryPillButtonStyle: ButtonStyle {
    var tint: Color
    var fullWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        PillButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            tint: tint,
            fullWidth: fullWidth,
            kind: .primary
        )
    }
}

struct SoftPillButtonStyle: ButtonStyle {
    var fullWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        PillButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            tint: .primary,
            fullWidth: fullWidth,
            kind: .soft
        )
    }
}

private struct PillButtonBody<Label: View>: View {
    enum Kind { case primary, soft }

    let label: Label
    let isPressed: Bool
    let tint: Color
    let fullWidth: Bool
    let kind: Kind
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        label
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(kind == .primary ? Color.white : Color.primary.opacity(0.88))
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background {
                switch kind {
                case .primary:
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(tint.opacity(isPressed ? 0.80 : 1))
                case .soft:
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(isPressed ? 0.11 : 0.055))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.75)
                        )
                }
            }
            .opacity(isEnabled ? 1 : 0.4)
    }
}

struct HeroPrimaryButtonStyle: ButtonStyle {
    var tint: Color

    func makeBody(configuration: Configuration) -> some View {
        HeroButtonBody(label: configuration.label, isPressed: configuration.isPressed, kind: .primary, tint: tint)
    }
}

struct HeroGlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HeroButtonBody(label: configuration.label, isPressed: configuration.isPressed, kind: .glass, tint: .white)
    }
}

private struct HeroButtonBody<Label: View>: View {
    enum Kind { case primary, glass }

    let label: Label
    let isPressed: Bool
    let kind: Kind
    let tint: Color
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(kind == .primary ? tint : Color.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background {
                switch kind {
                case .primary:
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.white)
                case .glass:
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.white.opacity(isPressed ? 0.24 : 0.14))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.white.opacity(0.24), lineWidth: 1))
                }
            }
            .opacity(isEnabled ? (isPressed ? 0.85 : 1) : 0.45)
            .scaleEffect(isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: isPressed)
    }
}

// MARK: - Segmented control

struct PillSegment<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    var icon: String?
    var id: Value { value }
}

struct PillSegmentedControl<Value: Hashable>: View {
    let options: [PillSegment<Value>]
    @Binding var selection: Value
    let tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = selection == option.value
                Button {
                    selection = option.value
                } label: {
                    HStack(spacing: 5) {
                        if let icon = option.icon {
                            Image(systemName: icon)
                                .font(.system(size: 11, weight: .medium))
                        }
                        Text(option.title)
                            .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color(nsColor: .controlBackgroundColor))
                                .shadow(color: Color.black.opacity(0.10), radius: 1.5, x: 0, y: 0.5)
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .fixedSize(horizontal: true, vertical: false)
    }
}

// MARK: - Chips and tiles

struct TagChip: View {
    let text: String
    var systemImage: String?
    var color: Color = .secondary

    var body: some View {
        HStack(spacing: 3.5) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 9, weight: .bold))
            }
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 7)
        .padding(.vertical, 2.5)
        .background(color.opacity(0.11), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

struct IconTile: View {
    let systemImage: String
    let tint: Color
    var size: CGFloat = 34
    var cornerRadius: CGFloat = 10

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.43, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(tint.opacity(0.12))
            )
    }
}

struct StatTile: View {
    let icon: String
    let tint: Color
    let title: String
    let value: String
    let subtitle: String
    var progress: Double?
    var action: (() -> Void)?

    @State private var hovering = false

    var body: some View {
        let body = VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            Text(value)
                .font(.system(size: 23, weight: .semibold).monospacedDigit())
                .foregroundStyle(.primary)
            Group {
                if let progress {
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.07))
                            Capsule()
                                .fill(tint)
                                .frame(width: max(6, geometry.size.width * min(max(progress, 0), 1)))
                        }
                    }
                    .frame(height: 4)
                } else {
                    Color.clear.frame(height: 4)
                }
            }
            Text(subtitle)
                .font(.system(size: 11.5, weight: .regular))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .glassCard(padding: 13, radius: 12)
        .scaleEffect(hovering && action != nil ? 1.018 : 1)
        .animation(.spring(response: 0.28, dampingFraction: 0.8), value: hovering)

        if let action {
            Button(action: action) { body }
                .buttonStyle(.plain)
                .onHover { hovering = $0 }
        } else {
            body
        }
    }
}

// MARK: - Brand and sidebar chrome

struct BrandMark: View {
    let tint: Color
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                .fill(tint)
            Text("S")
                .font(.system(size: size * 0.52, weight: .heavy))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

struct SidebarButtonStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct VisualEffectBackground: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        DragView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
    }
}

struct AppCanvasBackground: View {
    let accent: Color
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Color(nsColor: .windowBackgroundColor)
            .ignoresSafeArea()
    }
}

// MARK: - Due date phrase

struct DuePhrase {
    let text: String
    let color: Color
}

func duePhrase(
    for date: Date,
    now: Date = Date(),
    strings: PlannerStrings,
    calendar: Calendar = .current
) -> DuePhrase {
    let today = calendar.startOfDay(for: now)
    let dueDay = calendar.startOfDay(for: date)
    let dayDiff = calendar.dateComponents([.day], from: today, to: dueDay).day ?? 0
    if date < now {
        if dayDiff < 0 {
            return DuePhrase(text: strings.dueOverdueDays(-dayDiff), color: .red)
        }
        return DuePhrase(text: strings.dueOverdue, color: .red)
    }
    if dayDiff == 0 {
        let minutes = Int(date.timeIntervalSince(now) / 60)
        if minutes < 60 {
            return DuePhrase(text: strings.dueInMinutes(max(minutes, 1)), color: .orange)
        }
        return DuePhrase(text: strings.dueToday, color: .orange)
    }
    if dayDiff == 1 {
        return DuePhrase(text: strings.dueTomorrow, color: .orange)
    }
    return DuePhrase(text: strings.dueInDays(dayDiff), color: .secondary)
}
