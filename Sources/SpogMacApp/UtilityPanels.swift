#if canImport(SwiftUI)
    import SwiftUI
    import AppKit
    import UniformTypeIdentifiers
    import AVFoundation
    import SpogMacCore

    private func localized(_ language: AppLanguage, _ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    /// Clipboard data is kept in memory unless the user explicitly exports it.
    final class ClipboardSession: ObservableObject {
        @Published private(set) var enabled = false
        @Published private(set) var paused = false
        @Published private(set) var history = ClipboardHistory()
        @Published private(set) var collection = ClipboardCollection()
        @Published var retentionHours = 24
        @Published var message: String?
        private var lastChange = 0

        func enable(_ value: Bool) {
            enabled = value
            paused = false
            lastChange = NSPasteboard.general.changeCount
            if !value {
                history.clear()
                collection.clear()
            }
            message = nil
        }

        func togglePause() {
            paused.toggle()
            lastChange = NSPasteboard.general.changeCount
        }

        func tick() {
            guard enabled else { return }
            let cutoff = Date().addingTimeInterval(-Double(retentionHours) * 3600)
            if history.items.contains(where: { $0.copiedAt < cutoff }) {
                _ = history.prune(olderThan: cutoff)
            }
            for item in collection.entries where item.copiedAt < cutoff {
                _ = collection.remove(id: item.id)
            }
            guard !paused else { return }
            let board = NSPasteboard.general
            guard board.changeCount != lastChange else { return }
            lastChange = board.changeCount
            let types = (board.types ?? []).map(\.rawValue)
            guard !types.contains(where: { ClipboardSecretDetector.sensitiveTypes.contains($0) }),
                let text = board.string(forType: .string),
                !ClipboardSecretDetector.shouldSkip(text: text, types: types, excludeSecrets: true)
            else { return }
            _ = history.add(text)
        }

        func copy(_ text: String) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            lastChange = NSPasteboard.general.changeCount
        }

        func remove(_ id: UUID) { _ = history.remove(id: id) }
        func collect(_ item: ClipboardItem) { _ = collection.append(item) }
        func removeCollected(_ id: UUID) { _ = collection.remove(id: id) }
        func clear() {
            history.clear()
            collection.clear()
        }

        func restore(_ backup: ClipboardBackup) {
            let cutoff = Date().addingTimeInterval(-Double(retentionHours) * 3600)
            func allowed(_ item: ClipboardItem) -> Bool {
                item.copiedAt >= cutoff
                    && !ClipboardSecretDetector.shouldSkip(text: item.text, types: [], excludeSecrets: true)
            }
            history = ClipboardHistory(items: backup.history.items.filter(allowed))
            collection = ClipboardCollection(entries: backup.collection.entries.filter(allowed))
        }
    }

    struct ClipboardPanel: View {
        @ObservedObject var session: ClipboardSession
        let language: AppLanguage
        @State private var confirmClear = false
        @State private var confirmExport = false
        @State private var pendingBackup: ClipboardBackup?
        @State private var showImport = false
        @State private var hoveredItemID: UUID?
        private func tr(_ ru: String, _ en: String) -> String { localized(language, ru, en) }

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(tr("Буфер обмена", "Clipboard"))
                            .font(.system(size: 25, weight: .bold))
                        Text(tr("Хранится только в памяти этого Mac.", "Stays in memory on this Mac only."))
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)
                    }

                    headerCard

                    if session.enabled {
                        if let message = session.message {
                            Text(message)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 4)
                        }
                        historyCard
                        collectionCard
                        footerCard
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 42)
                .padding(.bottom, 30)
                .frame(maxWidth: 860, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .alert(tr("Экспортировать историю?", "Export clipboard history?"), isPresented: $confirmExport) {
                Button(tr("Экспорт…", "Export…")) { exportBackup() }
                Button(tr("Отмена", "Cancel"), role: .cancel) {}
            } message: {
                Text(tr("Файл будет содержать скопированный текст. Проверьте его перед передачей.",
                        "The file contains copied text. Review it before sharing."))
            }
            .alert(tr("Заменить текущую историю?", "Replace current history?"), isPresented: $showImport) {
                Button(tr("Импортировать", "Import"), role: .destructive) {
                    if let pendingBackup { session.restore(pendingBackup) }
                    pendingBackup = nil
                }
                Button(tr("Отмена", "Cancel"), role: .cancel) { pendingBackup = nil }
            }
            .confirmationDialog(
                tr("Очистить историю и сборку?", "Clear history and collection?"), isPresented: $confirmClear
            ) {
                Button(tr("Очистить", "Clear"), role: .destructive) { session.clear() }
                Button(tr("Отмена", "Cancel"), role: .cancel) {}
            }
        }

        private var headerCard: some View {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    IconTile(
                        systemImage: session.enabled ? "doc.on.clipboard.fill" : "doc.on.clipboard",
                        tint: Color.accentColor,
                        size: 36,
                        cornerRadius: 10
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("История буфера", "Clipboard history"))
                            .font(.system(size: 14, weight: .semibold))
                        HStack(spacing: 5) {
                            Circle()
                                .fill(session.enabled ? (session.paused ? Color.orange : Color.green) : Color.secondary.opacity(0.5))
                                .frame(width: 6, height: 6)
                            Text(
                                session.enabled
                                    ? (session.paused ? tr("На паузе", "Paused") : tr("Активна", "Active"))
                                    : tr("Выключена", "Off")
                            )
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Toggle("", isOn: Binding(get: { session.enabled }, set: { session.enable($0) }))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
                if session.enabled {
                    Divider()
                    HStack(spacing: 8) {
                        Button {
                            session.togglePause()
                        } label: {
                            Label(
                                session.paused ? tr("Продолжить", "Resume") : tr("Пауза", "Pause"),
                                systemImage: session.paused ? "play.fill" : "pause.fill"
                            )
                        }
                        .buttonStyle(PrimaryPillButtonStyle(tint: Color.accentColor))
                        Picker(tr("Хранить", "Keep"), selection: $session.retentionHours) {
                            Text(tr("1 час", "1 hour")).tag(1)
                            Text(tr("24 часа", "24 hours")).tag(24)
                            Text(tr("7 дней", "7 days")).tag(168)
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .frame(width: 120)
                        Spacer()
                        Button(tr("Очистить", "Clear"), role: .destructive) { confirmClear = true }
                            .buttonStyle(SoftPillButtonStyle())
                    }
                }
            }
            .glassCard(padding: 15)
        }

        private var historyCard: some View {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(tr("История", "History"))
                        .font(.system(size: 13, weight: .semibold))
                    Text("\(session.history.items.count)")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Color.accentColor.opacity(0.12), in: Capsule())
                    Spacer()
                }
                if session.history.items.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 26, weight: .regular))
                            .foregroundStyle(.tertiary)
                        Text(tr("Скопируйте текст в другом приложении — он появится здесь.", "Copy text in another app and it will show up here."))
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                } else {
                    VStack(spacing: 0) {
                        ForEach(session.history.items) { item in
                            historyRow(item)
                            if item.id != session.history.items.last?.id {
                                Divider().opacity(0.6)
                            }
                        }
                    }
                }
            }
            .glassCard(padding: 15)
        }

        private func historyRow(_ item: ClipboardItem) -> some View {
            let hovering = hoveredItemID == item.id
            return HStack(spacing: 10) {
                Image(systemName: "text.alignleft")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.preview)
                        .font(.system(size: 12.5, weight: .medium))
                        .lineLimit(2)
                    Text(item.copiedAt.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 10.5).monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
                Spacer(minLength: 8)
                HStack(spacing: 2) {
                    rowIconButton("plus", help: tr("В сборку", "Add to collection")) { session.collect(item) }
                    rowIconButton("doc.on.doc", help: tr("Скопировать", "Copy")) { session.copy(item.text) }
                    rowIconButton("trash", help: tr("Удалить", "Delete")) { session.remove(item.id) }
                }
                .opacity(hovering ? 1 : 0.55)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(hovering ? 0.045 : 0))
            )
            .onHover { hoveredItemID = $0 ? item.id : (hoveredItemID == item.id ? nil : hoveredItemID) }
            .animation(.easeOut(duration: 0.12), value: hovering)
        }

        private func rowIconButton(_ icon: String, help: String, action: @escaping () -> Void) -> some View {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(help)
        }

        private var collectionCard: some View {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(tr("Сборка", "Collection"))
                        .font(.system(size: 13, weight: .semibold))
                    Text("\(session.collection.entries.count)")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !session.collection.isEmpty {
                        Button(tr("Скопировать всё", "Copy all")) {
                            session.copy(session.collection.combinedText)
                        }
                        .buttonStyle(SoftPillButtonStyle())
                    }
                }
                if session.collection.isEmpty {
                    Text(tr("Добавляйте фрагменты из истории кнопкой +.", "Add items from history with +."))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(session.collection.entries) { item in
                            HStack(spacing: 10) {
                                Image(systemName: "link")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(Color.accentColor)
                                    .frame(width: 20)
                                Text(item.preview)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                rowIconButton("minus.circle", help: tr("Убрать", "Remove")) {
                                    session.removeCollected(item.id)
                                }
                            }
                            .padding(.vertical, 7)
                            if item.id != session.collection.entries.last?.id {
                                Divider().opacity(0.6)
                            }
                        }
                    }
                }
            }
            .glassCard(padding: 15)
        }

        private var footerCard: some View {
            HStack(spacing: 8) {
                Button {
                    confirmExport = true
                } label: {
                    Label(tr("Экспорт…", "Export…"), systemImage: "square.and.arrow.up")
                }
                .buttonStyle(SoftPillButtonStyle())
                Button {
                    chooseBackup()
                } label: {
                    Label(tr("Импорт…", "Import…"), systemImage: "square.and.arrow.down")
                }
                .buttonStyle(SoftPillButtonStyle())
                Spacer()
            }
        }

        private func exportBackup() {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.json]
            panel.nameFieldStringValue = "spog-clipboard.json"
            guard panel.runModal() == .OK, let url = panel.url else { return }
            do {
                try ClipboardBackupStore.write(
                    ClipboardBackup(history: session.history, collection: session.collection), to: url)
                session.message = tr("Экспорт завершён.", "Export complete.")
            } catch {
                session.message = error.localizedDescription
            }
        }

        private func chooseBackup() {
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.json]
            panel.canChooseDirectories = false
            guard panel.runModal() == .OK, let url = panel.url else { return }
            do {
                pendingBackup = try ClipboardBackupStore.read(from: url)
                showImport = true
            } catch {
                session.message = error.localizedDescription
            }
        }
    }

    final class AtmospherePlayer: ObservableObject {
        @Published var kind: NoiseGenerator.Kind = .rain
        @Published var volume = 0.35 {
            didSet { player?.volume = Float(volume) }
        }
        @Published var sleepMinutes = 0
        @Published private(set) var playing = false
        @Published var error = false
        private var player: AVAudioPlayer?
        private var deadline: Date?

        func play() {
            do {
                let data = NoiseWAV.make(kind: kind, seconds: 4)
                let newPlayer = try AVAudioPlayer(data: data)
                newPlayer.numberOfLoops = -1
                newPlayer.volume = Float(volume)
                guard newPlayer.play() else {
                    error = true
                    return
                }
                player?.stop()
                player = newPlayer
                playing = true
                error = false
                deadline = sleepMinutes > 0 ? Date().addingTimeInterval(Double(sleepMinutes) * 60) : nil
            } catch { self.error = true }
        }

        func stop() {
            player?.stop()
            player = nil
            playing = false
            deadline = nil
        }

        func apply(kind: NoiseGenerator.Kind, volume: Double, sleepMinutes: Int) {
            let wasPlaying = playing
            self.kind = kind
            self.volume = volume
            self.sleepMinutes = sleepMinutes
            if wasPlaying { play() }
        }

        func updateTimer() {
            deadline = sleepMinutes > 0 && playing ? Date().addingTimeInterval(Double(sleepMinutes) * 60) : nil
        }

        func tick() {
            if let deadline, Date() >= deadline { stop() }
        }
    }

    struct AmbientVisualizer: View {
        let isPlaying: Bool
        let tint: Color
        let intensity: Double
        let reduceMotion: Bool

        var body: some View {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isPlaying || reduceMotion)) { timeline in
                Canvas { context, size in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    let barCount = 24
                    let gap: CGFloat = 4
                    let barWidth = max(2, (size.width - gap * CGFloat(barCount - 1)) / CGFloat(barCount))
                    for index in 0..<barCount {
                        let phase = Double(index) * 0.52
                        let waveA = sin(time * 2.1 + phase) * 0.5 + 0.5
                        let waveB = sin(time * 1.25 + phase * 1.7) * 0.5 + 0.5
                        let energy = waveA * 0.6 + waveB * 0.4
                        let amplitude = isPlaying ? (0.28 + intensity * 0.72) * (0.55 + energy * 0.45) : 0.22 + energy * 0.1
                        let height = max(3, size.height * CGFloat(amplitude))
                        let x = CGFloat(index) * (barWidth + gap)
                        let rect = CGRect(x: x, y: (size.height - height) / 2, width: barWidth, height: height)
                        context.fill(
                            Path(roundedRect: rect, cornerRadius: barWidth / 2),
                            with: .color(tint.opacity(isPlaying ? 0.9 : 0.32))
                        )
                    }
                }
            }
            .animation(.easeInOut(duration: 0.35), value: isPlaying)
            .accessibilityHidden(true)
        }
    }

    struct AtmospherePanel: View {
        @ObservedObject var player: AtmospherePlayer
        let language: AppLanguage
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hoveringPreset: String?
        @State private var hoveringKind: NoiseGenerator.Kind?

        private func tr(_ ru: String, _ en: String) -> String { localized(language, ru, en) }

        private func title(_ kind: NoiseGenerator.Kind) -> String {
            switch kind {
            case .white: return tr("Белый шум", "White noise")
            case .pink: return tr("Розовый шум", "Pink noise")
            case .brown: return tr("Коричневый шум", "Brown noise")
            case .rain: return tr("Дождь", "Rain")
            }
        }

        private func icon(_ kind: NoiseGenerator.Kind) -> String {
            switch kind {
            case .white: return "waveform"
            case .pink: return "waveform.path"
            case .brown: return "waveform.path.ecg"
            case .rain: return "cloud.rain.fill"
            }
        }

        private func tint(_ kind: NoiseGenerator.Kind) -> Color {
            switch kind {
            case .white: return .gray
            case .pink: return .pink
            case .brown: return .orange
            case .rain: return .blue
            }
        }

        private struct Preset: Identifiable {
            let id: String
            let title: String
            let icon: String
            let kind: NoiseGenerator.Kind
            let volume: Double
            let sleepMinutes: Int
        }

        private var presets: [Preset] {
            [
                Preset(id: "quiet", title: tr("Тихо", "Quiet"), icon: "moon.fill", kind: .brown, volume: 0.2, sleepMinutes: 0),
                Preset(id: "focus", title: tr("Фокус", "Focus"), icon: "target", kind: .pink, volume: 0.35, sleepMinutes: 30),
                Preset(id: "rest", title: tr("Отдых", "Rest"), icon: "cup.and.saucer.fill", kind: .rain, volume: 0.3, sleepMinutes: 15),
            ]
        }

        private func isActive(_ preset: Preset) -> Bool {
            player.kind == preset.kind && abs(player.volume - preset.volume) < 0.03 && player.sleepMinutes == preset.sleepMinutes
        }

        private let sleepOptions = [0, 15, 30, 60, 120]

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(tr("Атмосфера", "Atmosphere"))
                            .font(.system(size: 25, weight: .bold))
                        Text(tr("Звуки без сети — для фокуса и отдыха.", "Offline soundscapes for focus and rest."))
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)
                    }

                    playerCard
                    presetsRow
                    soundsGrid
                    Text(tr("Звук генерируется на этом Mac без подключения к сети.", "Sound is generated on this Mac without a network connection."))
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 28)
                .padding(.top, 42)
                .padding(.bottom, 32)
                .frame(maxWidth: 960, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }

        private var playerCard: some View {
            let activeTint = tint(player.kind)
            return HStack(alignment: .center, spacing: 22) {
                AmbientVisualizer(
                    isPlaying: player.playing,
                    tint: activeTint,
                    intensity: player.volume,
                    reduceMotion: reduceMotion
                )
                .frame(width: 168, height: 110)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(player.playing ? activeTint : Color.secondary.opacity(0.5))
                            .frame(width: 6, height: 6)
                        Text(player.playing ? tr("СЕЙЧАС ИГРАЕТ", "NOW PLAYING") : tr("ГОТОВО К ЗАПУСКУ", "READY"))
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.9)
                            .foregroundStyle(player.playing ? activeTint : Color.secondary)
                    }
                    Text(title(player.kind))
                        .font(.system(size: 25, weight: .bold))
                        .contentTransition(.opacity)

                    HStack(spacing: 12) {
                        Button {
                            if player.playing { player.stop() } else { player.play() }
                        } label: {
                            Image(systemName: player.playing ? "pause.fill" : "play.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 42, height: 42)
                                .background(
                                    Circle()
                                        .fill(Color.accentColor)
                                        .shadow(color: Color.accentColor.opacity(player.playing ? 0.45 : 0.18), radius: player.playing ? 10 : 4, x: 0, y: 3)
                                )
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .help(player.playing ? tr("Остановить", "Stop") : tr("Воспроизвести", "Play"))

                        HStack(spacing: 7) {
                            Image(systemName: "speaker.fill")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                            Slider(value: $player.volume, in: 0...1)
                                .frame(width: 150)
                            Text("\(Int(player.volume * 100))%")
                                .font(.system(size: 11, weight: .medium).monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 34, alignment: .trailing)
                        }
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "moon.stars")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.trailing, 2)
                        ForEach(sleepOptions, id: \.self) { minutes in
                            let selected = player.sleepMinutes == minutes
                            Button {
                                player.sleepMinutes = minutes
                                player.updateTimer()
                            } label: {
                                Text(minutes == 0 ? tr("Выкл.", "Off") : tr("\(minutes) мин", "\(minutes) min"))
                                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(selected ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.05))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(20)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                    if player.playing {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(
                                RadialGradient(
                                    colors: [activeTint.opacity(0.18), Color.clear],
                                    center: .leading,
                                    startRadius: 10,
                                    endRadius: 460
                                )
                            )
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        player.playing ? activeTint.opacity(0.40) : Color(nsColor: .separatorColor).opacity(0.6),
                        lineWidth: 1
                    )
            )
            .animation(.easeInOut(duration: 0.35), value: player.playing)
            .animation(.easeInOut(duration: 0.3), value: player.kind)
            .overlay(alignment: .bottomLeading) {
                if player.error {
                    Text(tr("Не удалось воспроизвести звук.", "Unable to play audio."))
                        .font(.system(size: 11))
                        .foregroundStyle(.red)
                        .padding(.horizontal, 22)
                        .padding(.bottom, 6)
                }
            }
        }

        private var presetsRow: some View {
            HStack(spacing: 12) {
                ForEach(presets) { preset in
                    let active = isActive(preset)
                    let hovered = hoveringPreset == preset.id
                    Button {
                        player.apply(kind: preset.kind, volume: preset.volume, sleepMinutes: preset.sleepMinutes)
                        if !player.playing { player.play() }
                    } label: {
                        HStack(spacing: 10) {
                            IconTile(systemImage: preset.icon, tint: tint(preset.kind), size: 32, cornerRadius: 9)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(preset.title)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(.primary)
                                Text("\(title(preset.kind)) · \(Int(preset.volume * 100))%")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            if active {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(nsColor: .controlBackgroundColor))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(
                                    active ? Color.accentColor.opacity(0.55) : Color(nsColor: .separatorColor).opacity(0.55),
                                    lineWidth: active ? 1.2 : 0.75
                                )
                        )
                        .scaleEffect(hovered && !reduceMotion ? 1.018 : 1)
                        .animation(.easeOut(duration: 0.14), value: hovered)
                    }
                    .buttonStyle(.plain)
                    .onHover { hoveringPreset = $0 ? preset.id : (hoveringPreset == preset.id ? nil : hoveringPreset) }
                }
            }
        }

        private var soundsGrid: some View {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], alignment: .leading, spacing: 12) {
                ForEach(NoiseGenerator.Kind.allCases, id: \.self) { kind in
                    let selected = player.kind == kind
                    let hovered = hoveringKind == kind
                    Button {
                        player.kind = kind
                        if player.playing { player.play() }
                    } label: {
                        HStack(spacing: 10) {
                            IconTile(systemImage: icon(kind), tint: tint(kind), size: 32, cornerRadius: 9)
                            Text(title(kind))
                                .font(.system(size: 13, weight: selected ? .semibold : .medium))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(tint(kind))
                            }
                        }
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(selected ? tint(kind).opacity(0.10) : Color(nsColor: .controlBackgroundColor))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(
                                    selected ? tint(kind).opacity(0.55) : Color(nsColor: .separatorColor).opacity(0.55),
                                    lineWidth: selected ? 1.2 : 0.75
                                )
                        )
                        .scaleEffect(hovered && !reduceMotion ? 1.02 : 1)
                        .animation(.easeOut(duration: 0.14), value: hovered)
                    }
                    .buttonStyle(.plain)
                    .onHover { hoveringKind = $0 ? kind : (hoveringKind == kind ? nil : hoveringKind) }
                }
            }
        }
    }
#endif
