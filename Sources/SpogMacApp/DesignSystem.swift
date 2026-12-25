import SwiftUI
import AppKit
import SpogMacCore

// MARK: - Theme tokens

/// Shared visual language for Spog Mac: deep graphite surfaces, soft hairline
/// highlights, generous radii and one restrained accent colour used only for
/// interactive and semantic emphasis.
enum SpogTheme {
    static let accent = Color(red: 0.47, green: 0.65, blue: 1.0)
    static let accentDeep = Color(red: 0.29, green: 0.48, blue: 0.96)
    static let positive = Color(red: 0.30, green: 0.80, blue: 0.58)
    static let warning = Color(red: 0.99, green: 0.68, blue: 0.30)
    static let danger = Color(red: 1.0, green: 0.40, blue: 0.40)

    static func darkCanvas(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.035, green: 0.037, blue: 0.047)
            : Color(nsColor: .windowBackgroundColor)
    }

    static func cardTop(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.098, green: 0.102, blue: 0.118)
            : Color.white
    }

    static func cardBottom(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.068, green: 0.071, blue: 0.084)
            : Color(red: 0.985, green: 0.985, blue: 0.990)
    }
}

// MARK: - Cards

private struct GlassCardModifier: ViewModifier {
    let padding: CGFloat
    let radius: CGFloat
    var elevated: Bool = true
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let dark = colorScheme == .dark
        let r = radius
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        return content
            .padding(padding)
            .background {
                ZStack {
                    shape.fill(
                        LinearGradient(
                            colors: [SpogTheme.cardTop(colorScheme), SpogTheme.cardBottom(colorScheme)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    shape.fill(
                        LinearGradient(
                            colors: dark
                                ? [Color.white.opacity(0.05), Color.white.opacity(0.0)]
                                : [Color.white.opacity(0.55), Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
                .shadow(
                    color: Color.black.opacity(dark ? (elevated ? 0.38 : 0.18) : (elevated ? 0.09 : 0.04)),
                    radius: elevated ? 16 : 6,
                    x: 0,
                    y: elevated ? 7 : 2
                )
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: dark
                            ? [Color.white.opacity(0.17), Color.white.opacity(0.045)]
                            : [Color.black.opacity(0.09), Color.black.opacity(0.035)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
            }
    }
}

extension View {
    func glassCard(padding: CGFloat = 18, radius: CGFloat = 16) -> some View {
        modifier(GlassCardModifier(padding: padding, radius: radius))
    }

    func hoverLift() -> some View {
        modifier(HoverLiftModifier())
    }
}

private struct HoverLiftModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
    }
}

struct PressScaleButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.97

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
    @Environment(\.colorScheme) private var colorScheme
    @State private var hovering = false

    var body: some View {
        let dark = colorScheme == .dark
        label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(primaryForeground(dark: dark))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background {
                switch kind {
                case .primary:
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(primaryFill(dark: dark))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(
                                    dark ? Color.white.opacity(0.55) : Color.white.opacity(0.12),
                                    lineWidth: 0.75
                                )
                        )
                        .shadow(
                            color: Color.black.opacity(dark ? 0.34 : 0.16),
                            radius: 6,
                            x: 0,
                            y: 2.5
                        )
                        .opacity(isPressed ? 0.86 : 1)
                case .soft:
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.primary.opacity(isPressed ? 0.14 : (hovering ? 0.105 : 0.06)))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            Color.primary.opacity(hovering ? 0.20 : 0.15),
                                            Color.primary.opacity(0.055),
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 0.75
                                )
                        )
                }
            }
            .opacity(isEnabled ? 1 : 0.42)
            .scaleEffect(isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.14), value: isPressed)
            .animation(.easeOut(duration: 0.14), value: hovering)
            .onHover { hovering = $0 }
    }

    private func primaryFill(dark: Bool) -> LinearGradient {
        if dark {
            return LinearGradient(
                colors: [Color.white, Color.white.opacity(0.84)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        return LinearGradient(
            colors: [Color.black.opacity(0.92), Color.black.opacity(0.78)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func primaryForeground(dark: Bool) -> Color {
        kind == .primary
            ? (dark ? Color.black.opacity(0.88) : Color.white)
            : Color.primary.opacity(0.92)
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
            .foregroundStyle(kind == .primary ? Color(nsColor: .windowBackgroundColor) : Color.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background {
                switch kind {
                case .primary:
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.primary)
                case .glass:
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.primary.opacity(isPressed ? 0.14 : 0.07))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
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
                            .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color.primary.opacity(0.16), Color.primary.opacity(0.09)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                        .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
                                )
                                .shadow(color: Color.black.opacity(0.18), radius: 3, y: 1)
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.6)
        )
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
                    .font(.system(size: 9, weight: .semibold))
            }
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 7.5)
        .padding(.vertical, 2.5)
        .background(color.opacity(0.13), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.16), lineWidth: 0.5))
    }
}

struct IconTile: View {
    let systemImage: String
    let tint: Color
    var size: CGFloat = 34
    var cornerRadius: CGFloat = 10

    var body: some View {
        let r = cornerRadius
        Image(systemName: systemImage)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tint.opacity(0.22), tint.opacity(0.10)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .strokeBorder(tint.opacity(0.20), lineWidth: 0.75)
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

    var body: some View {
        let body = VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(tint.opacity(0.16))
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 24, height: 24)
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.7)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            Text(value)
                .font(.system(size: 29, weight: .semibold, design: .rounded).monospacedDigit())
                .tracking(-0.5)
                .foregroundStyle(.primary)
            Group {
                if let progress {
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.08))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [tint, tint.opacity(0.72)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(6, geometry.size.width * min(max(progress, 0), 1)))
                        }
                    }
                    .frame(height: 4)
                } else {
                    Color.clear.frame(height: 4)
                }
            }
            Text(subtitle)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .glassCard(padding: 14, radius: 14)

        if let action {
            Button(action: action) { body }
                .buttonStyle(PressScaleButtonStyle(scale: 0.985))
        } else {
            body
        }
    }
}

// MARK: - Brand and sidebar chrome

struct BrandMark: View {
    let tint: Color
    var size: CGFloat = 34
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: dark
                            ? [Color.white, Color(red: 0.78, green: 0.80, blue: 0.86)]
                            : [Color(red: 0.14, green: 0.15, blue: 0.18), Color.black],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                        .strokeBorder(Color.white.opacity(dark ? 0.55 : 0.12), lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(dark ? 0.45 : 0.18), radius: 6, x: 0, y: 3)
            Text("S")
                .font(.system(size: size * 0.52, weight: .bold, design: .rounded))
                .foregroundStyle(dark ? Color.black.opacity(0.86) : Color.white)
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
            SpogTheme.darkCanvas(colorScheme)
            if colorScheme == .dark {
                RadialGradient(
                    colors: [SpogTheme.accent.opacity(0.10), Color.clear],
                    center: .topTrailing,
                    startRadius: 10,
                    endRadius: 620
                )
                RadialGradient(
                    colors: [Color.white.opacity(0.045), Color.clear],
                    center: .topLeading,
                    startRadius: 10,
                    endRadius: 460
                )
            } else {
                RadialGradient(
                    colors: [SpogTheme.accent.opacity(0.07), Color.clear],
                    center: .topTrailing,
                    startRadius: 10,
                    endRadius: 680
                )
            }
        }
        .ignoresSafeArea()
    }
}

struct SidebarCanvas: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if colorScheme == .dark {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.078, green: 0.082, blue: 0.098),
                        Color(red: 0.050, green: 0.053, blue: 0.064),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                LinearGradient(
                    colors: [Color.white.opacity(0.035), Color.clear],
                    startPoint: .topLeading,
                    endPoint: .center
                )
            }
            .ignoresSafeArea()
        } else {
            ZStack {
                Color(nsColor: .controlBackgroundColor)
                LinearGradient(
                    colors: [Color.white.opacity(0.55), Color.clear],
                    startPoint: .top,
                    endPoint: .center
                )
            }
            .ignoresSafeArea()
        }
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
            return DuePhrase(text: strings.dueInMinutes(max(minutes, 1)), color: .secondary)
        }
        return DuePhrase(text: strings.dueToday, color: .secondary)
    }
    if dayDiff == 1 {
        return DuePhrase(text: strings.dueTomorrow, color: .secondary)
    }
    return DuePhrase(text: strings.dueInDays(dayDiff), color: .secondary)
}
