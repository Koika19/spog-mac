import SwiftUI
import AppKit
import SpogMacCore

// MARK: - Cards

private struct GlassCardModifier: ViewModifier {
    let padding: CGFloat
    let radius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(colorScheme == .dark ? 0.05 : 0.42),
                                        Color.white.opacity(0),
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                    .shadow(
                        color: Color.black.opacity(colorScheme == .dark ? 0.32 : 0.07),
                        radius: 16,
                        x: 0,
                        y: 7
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.06),
                        lineWidth: 1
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

    func body(content: Content) -> some View {
        content
            .offset(y: hovering ? -2 : 0)
            .animation(.easeOut(duration: 0.16), value: hovering)
            .onHover { hovering = $0 }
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
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(kind == .primary ? Color.white : Color.primary.opacity(0.85))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background {
                switch kind {
                case .primary:
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [tint, tint.opacity(0.78)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                        .shadow(color: tint.opacity(isPressed ? 0.12 : 0.32), radius: isPressed ? 4 : 9, x: 0, y: isPressed ? 2 : 4)
                case .soft:
                    Capsule()
                        .fill(Color.primary.opacity(isPressed ? 0.13 : 0.07))
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.07), lineWidth: 1))
                }
            }
            .opacity(isEnabled ? (isPressed ? 0.86 : 1) : 0.42)
            .scaleEffect(isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: isPressed)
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
            .padding(.horizontal, 14)
            .padding(.vertical, 8.5)
            .background {
                switch kind {
                case .primary:
                    Capsule()
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.12), radius: 8, x: 0, y: 3)
                case .glass:
                    Capsule()
                        .fill(Color.white.opacity(isPressed ? 0.28 : 0.17))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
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
        HStack(spacing: 4) {
            ForEach(options) { option in
                let isSelected = selection == option.value
                Button {
                    if reduceMotion {
                        selection = option.value
                    } else {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                            selection = option.value
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        if let icon = option.icon {
                            Image(systemName: icon)
                                .font(.system(size: 11, weight: .semibold))
                        }
                        Text(option.title)
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(isSelected ? Color.white : Color.primary.opacity(0.65))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6.5)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [tint, tint.opacity(0.8)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .shadow(color: tint.opacity(0.3), radius: 5, x: 0, y: 2)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.primary.opacity(0.055), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.05), lineWidth: 1))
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
        .padding(.horizontal, 7.5)
        .padding(.vertical, 3)
        .background(color.opacity(0.12), in: Capsule())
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
                    .fill(
                        LinearGradient(
                            colors: [tint.opacity(0.20), tint.opacity(0.10)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(tint.opacity(0.18), lineWidth: 1)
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
            HStack(spacing: 8) {
                IconTile(systemImage: icon, tint: tint, size: 28, cornerRadius: 8)
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            Text(value)
                .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.primary)
            if let progress {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.07))
                        Capsule()
                            .fill(LinearGradient(colors: [tint, tint.opacity(0.65)], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(6, geometry.size.width * min(max(progress, 0), 1)))
                    }
                }
                .frame(height: 5)
            }
            Text(subtitle)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14, radius: 16)
        .offset(y: hovering && action != nil ? -2 : 0)
        .animation(.easeOut(duration: 0.15), value: hovering)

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
                .fill(
                    LinearGradient(
                        colors: [tint, tint.opacity(0.62)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: tint.opacity(0.4), radius: 8, x: 0, y: 4)
            Text("S")
                .font(.system(size: size * 0.52, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Image(systemName: "sparkle")
                .font(.system(size: size * 0.22, weight: .bold))
                .foregroundStyle(.white.opacity(0.9))
                .offset(x: size * 0.28, y: -size * 0.28)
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
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            RadialGradient(
                colors: [accent.opacity(colorScheme == .dark ? 0.16 : 0.12), Color.clear],
                center: .topLeading,
                startRadius: 10,
                endRadius: 560
            )
            RadialGradient(
                colors: [accent.opacity(colorScheme == .dark ? 0.10 : 0.07), Color.clear],
                center: .bottomTrailing,
                startRadius: 10,
                endRadius: 640
            )
        }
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
