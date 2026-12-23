import SwiftUI
import SpogMacCore

private enum EyeRoutine: String, CaseIterable, Identifiable {
    case eyes
    case body
    case all

    var id: String { rawValue }

    var exercises: [EyeExercise] {
        switch self {
        case .eyes: return EyeExercise.all
        case .body: return EyeExercise.warmUpMoves
        case .all: return EyeExercise.warmUpMoves + EyeExercise.all
        }
    }

    func title(_ language: AppLanguage) -> String {
        switch self {
        case .eyes: return language == .ru ? "Зарядка для глаз" : "Eye exercises"
        case .body: return language == .ru ? "Разминка для тела" : "Body warm-up"
        case .all: return language == .ru ? "Всё вместе" : "Full routine"
        }
    }

    var icon: String {
        switch self {
        case .eyes: return "eye.fill"
        case .body: return "figure.cooldown"
        case .all: return "sparkles"
        }
    }
}

/// Guided eye-exercise and warm-up player with a printable step list.
struct EyeGuideSheet: View {
    let language: AppLanguage
    let onClose: () -> Void
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var routine: EyeRoutine = .eyes
    @State private var index = 0
    @State private var remaining = EyeExercise.all.first?.seconds ?? 20
    @State private var isRunning = false
    @State private var finished = false
    @State private var didNotify = false

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    private var exercises: [EyeExercise] {
        routine.exercises
    }

    private var current: EyeExercise {
        exercises[min(index, max(exercises.count - 1, 0))]
    }

    private var currentDuration: Int {
        max(current.seconds, 1)
    }

    private var stepProgress: Double {
        1 - Double(remaining) / Double(currentDuration)
    }

    private var totalRemaining: Int {
        let currentLeft = remaining
        let rest = exercises.dropFirst(index + 1).reduce(0) { $0 + $1.seconds }
        return currentLeft + rest
    }

    private func formatted(_ seconds: Int) -> String {
        let clamped = max(seconds, 0)
        return String(format: "%d:%02d", clamped / 60, clamped % 60)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HStack(alignment: .top, spacing: 0) {
                stepList
                Divider()
                player
            }
            Divider()
            footer
        }
        .frame(width: 760, height: 580)
        .background(Color(nsColor: .windowBackgroundColor))
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            tick()
        }
        .onChange(of: routine) { _ in
            resetRoutine()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            IconTile(systemImage: current.icon, tint: .green, size: 36, cornerRadius: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Разминка и зарядка для глаз", "Warm-up & eye exercises"))
                    .font(.system(size: 16, weight: .bold))
                Text(tr("Короткие шаги с таймером. Не торопись и дыши спокойно.", "Short timed steps. Take your time and breathe calmly."))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            PillSegmentedControl(
                options: EyeRoutine.allCases.map { item in
                    PillSegment(value: item, title: item.title(language), icon: item.icon)
                },
                selection: $routine,
                tint: .green
            )
            .frame(maxWidth: 360)
        }
        .padding(16)
    }

    private var stepList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text(tr("Гайд по упражнениям", "Exercise guide").uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 2)
                ForEach(Array(exercises.enumerated()), id: \.element.id) { offset, exercise in
                    stepRow(exercise, offset: offset)
                }
            }
            .padding(14)
        }
        .frame(width: 292)
    }

    private func stepRow(_ exercise: EyeExercise, offset: Int) -> some View {
        let isCurrent = offset == index
        return Button {
            jump(to: offset)
        } label: {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: exercise.icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isCurrent ? Color.accentColor : Color.secondary)
                    .frame(width: 24, height: 24)
                    .background(
                        (isCurrent ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.05)),
                        in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(exercise.title(for: language))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        Text("\(exercise.seconds)s")
                            .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                            .foregroundStyle(.tertiary)
                    }
                    Text(exercise.detail(for: language))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isCurrent ? Color.accentColor.opacity(0.09) : Color.primary.opacity(0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(isCurrent ? Color.accentColor.opacity(0.35) : Color.clear, lineWidth: 0.75)
            )
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var player: some View {
        VStack(spacing: 16) {
            if finished {
                Spacer()
                ZStack {
                    Circle()
                        .fill(Color.green.opacity(0.14))
                    Image(systemName: "checkmark")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.green)
                }
                .frame(width: 96, height: 96)
                Text(tr("Разминка завершена", "Warm-up complete"))
                    .font(.system(size: 18, weight: .bold))
                Text(tr("Отлично! Можно возвращаться к делам.", "Well done! You can get back to work."))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                HStack {
                    Text(tr("Шаг", "Step") + " \(index + 1) / \(exercises.count)")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(tr("Осталось", "Left") + " · \(formatted(totalRemaining))")
                        .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                ZStack {
                    Circle()
                        .stroke(Color.primary.opacity(0.07), lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: max(stepProgress, 0.006))
                        .stroke(
                            AngularGradient(
                                colors: [Color.green, Color.green.opacity(0.55), Color.green],
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 10, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : .linear(duration: 0.25), value: stepProgress)
                    VStack(spacing: 4) {
                        Image(systemName: current.icon)
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(.green)
                        Text("\(remaining)")
                            .font(.system(size: 38, weight: .bold).monospacedDigit())
                            .foregroundStyle(.primary)
                        Text(tr("сек", "sec"))
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 176, height: 176)

                VStack(spacing: 5) {
                    Text(current.title(for: language))
                        .font(.system(size: 17, weight: .bold))
                        .multilineTextAlignment(.center)
                    Text(current.detail(for: language))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: 330)

                HStack(spacing: 8) {
                    Button {
                        jump(to: max(index - 1, 0))
                    } label: {
                        Image(systemName: "backward.end.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 14, height: 14)
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .disabled(index == 0)
                    .help(tr("Назад", "Previous"))

                    Button {
                        isRunning.toggle()
                    } label: {
                        Label(
                            isRunning ? tr("Пауза", "Pause") : (stepProgress > 0.001 ? tr("Продолжить", "Resume") : tr("Старт", "Start")),
                            systemImage: isRunning ? "pause.fill" : "play.fill"
                        )
                        .frame(minWidth: 108)
                    }
                    .buttonStyle(PrimaryPillButtonStyle(tint: .green))

                    Button {
                        jump(to: index + 1, advance: true)
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 14, height: 14)
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .help(tr("Следующий шаг", "Next step"))
                }

                Text(tr("Напоминание нейтральное и не является медицинской рекомендацией.", "This is a neutral reminder and not medical advice."))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            if finished {
                Button(tr("Ещё раз", "Again")) {
                    resetRoutine()
                }
                .buttonStyle(SoftPillButtonStyle())
            } else {
                Button(tr("Сбросить", "Reset")) {
                    resetRoutine()
                }
                .buttonStyle(SoftPillButtonStyle())
            }
            Spacer()
            Button(tr("Готово", "Done")) {
                isRunning = false
                onClose()
            }
            .buttonStyle(PrimaryPillButtonStyle(tint: .accentColor))
            .keyboardShortcut(.cancelAction)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func tick() {
        guard isRunning, !finished else { return }
        if remaining > 1 {
            remaining -= 1
        } else {
            advanceAfterStep()
        }
    }

    private func advanceAfterStep() {
        if index + 1 < exercises.count {
            index += 1
            remaining = current.seconds
        } else {
            remaining = 0
            finished = true
            isRunning = false
            if !didNotify {
                didNotify = true
                onFinished()
            }
        }
    }

    private func jump(to newIndex: Int, advance: Bool = false) {
        guard !exercises.isEmpty else { return }
        if advance && newIndex >= exercises.count {
            remaining = 0
            finished = true
            isRunning = false
            if !didNotify {
                didNotify = true
                onFinished()
            }
            return
        }
        index = min(max(newIndex, 0), exercises.count - 1)
        remaining = current.seconds
        finished = false
        isRunning = advance ? true : false
        didNotify = false
    }

    private func resetRoutine() {
        index = 0
        remaining = exercises.first?.seconds ?? 20
        isRunning = false
        finished = false
        didNotify = false
    }
}

/// Compact guide card reused on the Help screen.
struct EyeExerciseGuideCard: View {
    let language: AppLanguage
    let onStart: () -> Void

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconTile(systemImage: "eye.fill", tint: .green, size: 32, cornerRadius: 9)
                VStack(alignment: .leading, spacing: 1) {
                    Text(tr("Гайд: зарядка для глаз", "Guide: eye exercises"))
                        .font(.system(size: 14, weight: .bold))
                    Text(tr("7 простых шагов примерно на 2 минуты.", "7 simple steps, about 2 minutes."))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Button(tr("Открыть тренажёр", "Open trainer")) {
                    onStart()
                }
                .buttonStyle(PrimaryPillButtonStyle(tint: .green))
            }
            VStack(alignment: .leading, spacing: 8) {
                ForEach(EyeExercise.all) { exercise in
                    HStack(alignment: .top, spacing: 9) {
                        Image(systemName: exercise.icon)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.green)
                            .frame(width: 22, height: 22)
                            .background(Color.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 6) {
                                Text(exercise.title(for: language))
                                    .font(.system(size: 12.5, weight: .semibold))
                                Text("\(exercise.seconds) \(tr("сек", "sec"))")
                                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(.tertiary)
                            }
                            Text(exercise.detail(for: language))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text(tr("Разминка для тела", "Body warm-up").uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                ForEach(EyeExercise.warmUpMoves) { exercise in
                    HStack(alignment: .top, spacing: 9) {
                        Image(systemName: exercise.icon)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.orange)
                            .frame(width: 22, height: 22)
                            .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 6) {
                                Text(exercise.title(for: language))
                                    .font(.system(size: 12.5, weight: .semibold))
                                Text("\(exercise.seconds) \(tr("сек", "sec"))")
                                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(.tertiary)
                            }
                            Text(exercise.detail(for: language))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            Text(tr("Упражнения нейтральные и не являются медицинской рекомендацией. При боли или дискомфорте сделай паузу.", "The exercises are neutral and not medical advice. Stop if you feel pain or discomfort."))
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.tertiary)
        }
    }
}
