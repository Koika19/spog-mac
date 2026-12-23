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
        @Published var kind: SoundKind = .rain
        @Published var volume = 0.35 {
            didSet { player?.volume = Float(volume) }
        }
        @Published var sleepMinutes = 0
        @Published private(set) var playing = false
        @Published private(set) var isLoading = false
        @Published var error = false
        private var player: AVAudioPlayer?
        private var deadline: Date?
        private var cache: [SoundKind: Data] = [:]
        private var loadToken = 0
        private var pendingPlay = false
        private let renderQueue = DispatchQueue(label: "com.koika19.spog.atmosphere", qos: .userInitiated)

        func play() {
            loadToken += 1
            let token = loadToken
            error = false
            pendingPlay = true
            if let data = cache[kind] {
                start(data, token: token)
                return
            }
            isLoading = true
            let requestedKind = kind
            renderQueue.async { [weak self] in
                let data = SoundWAV.make(kind: requestedKind)
                DispatchQueue.main.async {
                    guard let self else { return }
                    if !data.isEmpty { self.cache[requestedKind] = data }
                    guard self.loadToken == token, self.pendingPlay else { return }
                    guard !data.isEmpty else {
                        self.isLoading = false
                        self.error = true
                        return
                    }
                    self.start(data, token: token)
                }
            }
        }

        private func start(_ data: Data, token: Int) {
            guard token == loadToken, pendingPlay else { return }
            do {
                let newPlayer = try AVAudioPlayer(data: data)
                newPlayer.numberOfLoops = -1
                newPlayer.volume = Float(volume)
                newPlayer.prepareToPlay()
                guard newPlayer.play() else {
                    isLoading = false
                    self.error = true
                    return
                }
                player?.stop()
                player = newPlayer
                playing = true
                isLoading = false
                error = false
                deadline = sleepMinutes > 0 ? Date().addingTimeInterval(Double(sleepMinutes) * 60) : nil
            } catch {
                isLoading = false
                self.error = true
            }
        }

        func stop() {
            loadToken += 1
            pendingPlay = false
            player?.stop()
            player = nil
            playing = false
            isLoading = false
            deadline = nil
        }

        func toggle() {
            if playing || isLoading {
                stop()
            } else {
                play()
            }
        }

        func select(kind: SoundKind) {
            guard self.kind != kind else { return }
            let wasPlaying = playing || isLoading
            self.kind = kind
            error = false
            if wasPlaying {
                play()
            }
        }

        func apply(kind: SoundKind, volume: Double, sleepMinutes: Int) {
            let wasActive = playing || isLoading
            self.kind = kind
            self.volume = volume
            self.sleepMinutes = sleepMinutes
            if wasActive { play() }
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
                    let barCount = 28
                    let gap: CGFloat = 3.5
                    let barWidth = max(2, (size.width - gap * CGFloat(barCount - 1)) / CGFloat(barCount))
                    for index in 0..<barCount {
                        let phase = Double(index) * 0.52
                        let waveA = sin(time * 2.1 + phase) * 0.5 + 0.5
                        let waveB = sin(time * 1.25 + phase * 1.7) * 0.5 + 0.5
                        let energy = waveA * 0.6 + waveB * 0.4
                        let amplitude = isPlaying ? (0.22 + intensity * 0.78) * (0.5 + energy * 0.5) : 0.14 + energy * 0.08
                        let height = max(3, size.height * CGFloat(amplitude))
                        let x = CGFloat(index) * (barWidth + gap)
                        let rect = CGRect(x: x, y: (size.height - height) / 2, width: barWidth, height: height)
                        context.fill(
                            Path(roundedRect: rect, cornerRadius: barWidth / 2),
                            with: .color(tint.opacity(isPlaying ? 0.88 : 0.28))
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
        @State private var hoveringKind: SoundKind?

        private func tr(_ ru: String, _ en: String) -> String { localized(language, ru, en) }

        private func title(_ kind: SoundKind) -> String {
            switch kind {
            case .white: return tr("Белый шум", "White noise")
            case .pink: return tr("Розовый шум", "Pink noise")
            case .brown: return tr("Коричневый шум", "Brown noise")
            case .rain: return tr("Дождь", "Rain")
            case .ocean: return tr("Океан", "Ocean")
            case .wind: return tr("Ветер", "Wind")
            case .forest: return tr("Лес", "Forest")
            case .fire: return tr("Костёр", "Fireplace")
            case .stream: return tr("Ручей", "Stream")
            case .night: return tr("Ночь", "Night")
            case .cafe: return tr("Кафе", "Cafe")
            case .study: return tr("Учёба", "Study")
            case .coding: return tr("Кодинг", "Coding")
            case .work: return tr("Работа", "Work")
            case .cleaning: return tr("Уборка", "Cleaning")
            case .piano: return tr("Спокойное пианино", "Calm piano")
            }
        }

        private func subtitle(_ kind: SoundKind) -> String {
            switch kind {
            case .study: return tr("Тёплые аккорды и арпеджио", "Warm chords and arpeggios")
            case .coding: return tr("Мягкий lo-fi бит", "Mellow lo-fi beat")
            case .work: return tr("Ритмичный рабочий пульс", "Focused rhythmic pulse")
            case .cleaning: return tr("Бодрый энергичный бит", "Upbeat energetic beat")
            case .piano: return tr("Медленные светлые ноты", "Slow gentle piano notes")
            default: return ""
            }
        }

        private func icon(_ kind: SoundKind) -> String {
            switch kind {
            case .white: return "waveform"
            case .pink: return "waveform.path"
            case .brown: return "waveform.path.ecg"
            case .rain: return "cloud.rain.fill"
            case .ocean: return "water.waves"
            case .wind: return "wind"
            case .forest: return "leaf.fill"
            case .fire: return "flame.fill"
            case .stream: return "drop.fill"
            case .night: return "moon.stars.fill"
            case .cafe: return "cup.and.saucer.fill"
            case .study: return "book.fill"
            case .coding: return "chevron.left.forwardslash.chevron.right"
            case .work: return "briefcase.fill"
            case .cleaning: return "sparkles"
            case .piano: return "pianokeys"
            }
        }

        private func tint(_ kind: SoundKind) -> Color {
            switch kind {
            case .white: return .gray
            case .pink: return .pink
            case .brown: return .orange
            case .rain: return .blue
            case .ocean: return .cyan
            case .wind: return Color(red: 0.45, green: 0.62, blue: 0.72)
            case .forest: return .green
            case .fire: return Color(red: 0.95, green: 0.42, blue: 0.18)
            case .stream: return Color(red: 0.24, green: 0.68, blue: 0.86)
            case .night: return Color(red: 0.42, green: 0.42, blue: 0.82)
            case .cafe: return Color(red: 0.68, green: 0.48, blue: 0.32)
            case .study: return Color(red: 0.36, green: 0.56, blue: 0.86)
            case .coding: return Color(red: 0.48, green: 0.42, blue: 0.86)
            case .work: return Color(red: 0.15, green: 0.66, blue: 0.54)
            case .cleaning: return Color(red: 0.94, green: 0.55, blue: 0.2)
            case .piano: return Color(red: 0.56, green: 0.5, blue: 0.82)
            }
        }

        private struct Preset: Identifiable {
            let id: String
            let title: String
            let icon: String
            let kind: SoundKind
            let volume: Double
            let sleepMinutes: Int
        }

        private var presets: [Preset] {
            [
                Preset(id: "rain", title: tr("Дождь", "Rain"), icon: "cloud.rain.fill", kind: .rain, volume: 0.35, sleepMinutes: 30),
                Preset(id: "study", title: tr("Учёба", "Study"), icon: "book.fill", kind: .study, volume: 0.3, sleepMinutes: 0),
                Preset(id: "coding", title: tr("Кодинг", "Coding"), icon: "chevron.left.forwardslash.chevron.right", kind: .coding, volume: 0.28, sleepMinutes: 30),
                Preset(id: "work", title: tr("Работа", "Work"), icon: "briefcase.fill", kind: .work, volume: 0.3, sleepMinutes: 0),
                Preset(id: "clean", title: tr("Уборка", "Cleaning"), icon: "sparkles", kind: .cleaning, volume: 0.35, sleepMinutes: 0),
                Preset(id: "sleep", title: tr("Сон", "Sleep"), icon: "moon.fill", kind: .ocean, volume: 0.25, sleepMinutes: 60),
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
                        Text(tr("Звуки и музыка без сети — для фокуса и отдыха.", "Offline sounds and music for focus and rest."))
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)
                    }

                    playerCard
                    presetsRow
                    soundSection(
                        title: tr("Звуки природы", "Ambient soundscapes"),
                        kinds: SoundKind.ambientKinds
                    )
                    soundSection(
                        title: tr("Музыка для дел", "Music for tasks"),
                        kinds: SoundKind.musicKinds
                    )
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
            let active = player.playing || player.isLoading
            return HStack(alignment: .center, spacing: 22) {
                AmbientVisualizer(
                    isPlaying: player.playing,
                    tint: activeTint,
                    intensity: player.volume,
                    reduceMotion: reduceMotion
                )
                .frame(width: 178, height: 110)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(player.playing ? activeTint : (player.isLoading ? Color.orange : Color.secondary.opacity(0.5)))
                            .frame(width: 6, height: 6)
                        Text(
                            player.isLoading
                                ? tr("ГОТОВИМ ЗВУК", "PREPARING")
                                : (player.playing ? tr("СЕЙЧАС ИГРАЕТ", "NOW PLAYING") : tr("ГОТОВО К ЗАПУСКУ", "READY"))
                        )
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.9)
                            .foregroundStyle(player.playing ? activeTint : Color.secondary)
                    }
                    Text(title(player.kind))
                        .font(.system(size: 25, weight: .bold))
                        .contentTransition(.opacity)

                    HStack(spacing: 12) {
                        Button {
                            player.toggle()
                        } label: {
                            ZStack {
                                if player.isLoading {
                                    ProgressView()
                                        .controlSize(.small)
                                        .tint(.white)
                                } else {
                                    Image(systemName: player.playing ? "pause.fill" : "play.fill")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                            .frame(width: 42, height: 42)
                            .background(
                                Circle()
                                    .fill(Color.accentColor)
                                    .shadow(color: Color.accentColor.opacity(active ? 0.45 : 0.18), radius: active ? 10 : 4, x: 0, y: 3)
                            )
                            .contentShape(Circle())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .help(active ? tr("Остановить", "Stop") : tr("Воспроизвести", "Play"))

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
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 144), spacing: 12)], alignment: .leading, spacing: 12) {
                ForEach(presets) { preset in
                    let active = isActive(preset)
                    let hovered = hoveringPreset == preset.id
                    Button {
                        player.apply(kind: preset.kind, volume: preset.volume, sleepMinutes: preset.sleepMinutes)
                        if !(player.playing || player.isLoading) { player.play() }
                    } label: {
                        HStack(spacing: 10) {
                            IconTile(systemImage: preset.icon, tint: tint(preset.kind), size: 32, cornerRadius: 9)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(preset.title)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(.primary)
                                Text("\(Int(preset.volume * 100))%\(preset.sleepMinutes > 0 ? " · \(preset.sleepMinutes) \(tr("мин", "min"))" : "")")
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
                        .padding(11)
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

        private func soundSection(title sectionTitle: String, kinds: [SoundKind]) -> some View {
            VStack(alignment: .leading, spacing: 10) {
                Text(sectionTitle)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 2)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 176), spacing: 12)], alignment: .leading, spacing: 12) {
                    ForEach(kinds, id: \.self) { kind in
                        soundCard(kind)
                    }
                }
            }
        }

        private func soundCard(_ kind: SoundKind) -> some View {
            let selected = player.kind == kind
            let hovered = hoveringKind == kind
            return Button {
                player.select(kind: kind)
            } label: {
                HStack(spacing: 10) {
                    IconTile(systemImage: icon(kind), tint: tint(kind), size: 32, cornerRadius: 9)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title(kind))
                            .font(.system(size: 13, weight: selected ? .semibold : .medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if !subtitle(kind).isEmpty {
                            Text(subtitle(kind))
                                .font(.system(size: 10.5, weight: .regular))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    if selected {
                        Image(systemName: player.playing ? "waveform" : "checkmark")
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
#endif
