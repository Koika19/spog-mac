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
        private func tr(_ ru: String, _ en: String) -> String { localized(language, ru, en) }

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(tr("Буфер обмена", "Clipboard"))
                        .font(.largeTitle.bold())
                    Text(
                        tr(
                            "История хранится в памяти приложения до выхода. Секреты фильтруются по возможности. Передача в сеть отключена.",
                            "History stays in memory while the app runs. Secret filtering is best effort. Nothing is sent over the network."
                        )
                    )
                    .foregroundStyle(.secondary)
                    Toggle(
                        tr("Включить историю буфера", "Enable clipboard history"),
                        isOn: Binding(
                            get: { session.enabled }, set: { session.enable($0) }
                        ))
                    if session.enabled {
                        HStack {
                            Button(session.paused ? tr("Продолжить", "Resume") : tr("Пауза", "Pause")) {
                                session.togglePause()
                            }
                            Picker(tr("Хранить", "Retention"), selection: $session.retentionHours) {
                                Text(tr("1 час", "1 hour")).tag(1)
                                Text(tr("24 часа", "24 hours")).tag(24)
                                Text(tr("7 дней", "7 days")).tag(168)
                            }
                            .frame(maxWidth: 250)
                            Spacer()
                            Button(tr("Очистить", "Clear"), role: .destructive) { confirmClear = true }
                        }
                        HStack {
                            Button(tr("Экспорт…", "Export…")) { confirmExport = true }
                            Button(tr("Импорт…", "Import…")) { chooseBackup() }
                        }
                        if let message = session.message {
                            Text(message).font(.caption).foregroundStyle(.secondary)
                        }
                        Text(tr("Сборка по порядку", "Combined collection")).font(.headline)
                        if session.collection.isEmpty {
                            Text(tr("Добавьте элементы из истории кнопкой +.", "Add items from history with +."))
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(session.collection.entries) { item in
                                HStack {
                                    Text(item.preview).lineLimit(1)
                                    Spacer()
                                    Button {
                                        session.removeCollected(item.id)
                                    } label: {
                                        Image(systemName: "minus.circle")
                                    }
                                }
                            }
                            Button(tr("Скопировать сборку", "Copy combined")) {
                                session.copy(session.collection.combinedText)
                            }
                        }
                        Divider()
                        Text(tr("История", "History")).font(.headline)
                        if session.history.items.isEmpty {
                            Text(tr("Скопируйте текст в другом приложении.", "Copy text in another app."))
                                .foregroundStyle(.secondary)
                        }
                        ForEach(session.history.items) { item in
                            HStack {
                                Text(item.preview).lineLimit(2)
                                Spacer()
                                Button {
                                    session.collect(item)
                                } label: {
                                    Image(systemName: "plus.circle")
                                }
                                .help(tr("Добавить в сборку", "Add to collection"))
                                Button {
                                    session.copy(item.text)
                                } label: {
                                    Image(systemName: "doc.on.doc")
                                }
                                .help(tr("Скопировать", "Copy"))
                                Button {
                                    session.remove(item.id)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .help(tr("Удалить", "Delete"))
                            }
                            Divider()
                        }
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 42)
                .padding(.bottom, 30)
                .frame(maxWidth: 850, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .alert(tr("Экспортировать историю?", "Export clipboard history?"), isPresented: $confirmExport) {
                Button(tr("Экспорт…", "Export…")) { exportBackup() }
                Button(tr("Отмена", "Cancel"), role: .cancel) {}
            } message: {
                Text(
                    tr(
                        "Файл будет содержать скопированный текст. Проверьте его перед передачей.",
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

    struct AtmospherePanel: View {
        @ObservedObject var player: AtmospherePlayer
        let language: AppLanguage
        private func tr(_ ru: String, _ en: String) -> String { localized(language, ru, en) }

        private func title(_ kind: NoiseGenerator.Kind) -> String {
            switch kind {
            case .white: return tr("Белый шум", "White noise")
            case .pink: return tr("Розовый шум", "Pink noise")
            case .brown: return tr("Коричневый шум", "Brown noise")
            case .rain: return tr("Дождь", "Rain")
            }
        }

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(tr("Атмосфера", "Atmosphere")).font(.largeTitle.bold())
                    Text(
                        tr(
                            "Звуки создаются на Mac без подключения к сети.",
                            "Sounds are generated on your Mac without a network connection.")
                    )
                    .foregroundStyle(.secondary)
                    HStack {
                        Button(tr("Тихо", "Quiet")) { player.apply(kind: .brown, volume: 0.2, sleepMinutes: 0) }
                        Button(tr("Фокус", "Focus")) { player.apply(kind: .pink, volume: 0.35, sleepMinutes: 30) }
                        Button(tr("Отдых", "Rest")) { player.apply(kind: .rain, volume: 0.3, sleepMinutes: 15) }
                    }
                    Picker(
                        tr("Звук", "Sound"),
                        selection: Binding(
                            get: { player.kind },
                            set: { kind in
                                player.kind = kind
                                if player.playing { player.play() }
                            }
                        )
                    ) {
                        ForEach(NoiseGenerator.Kind.allCases, id: \.self) { kind in Text(title(kind)).tag(kind) }
                    }
                    HStack {
                        Text(tr("Громкость", "Volume"))
                        Slider(value: $player.volume, in: 0...1)
                        Text("\(Int(player.volume * 100))%").monospacedDigit()
                    }
                    Picker(tr("Таймер сна", "Sleep timer"), selection: $player.sleepMinutes) {
                        Text(tr("Выкл.", "Off")).tag(0)
                        ForEach([15, 30, 60, 120], id: \.self) { Text(tr("\($0) мин", "\($0) min")).tag($0) }
                    }
                    .onChange(of: player.sleepMinutes) { _ in player.updateTimer() }
                    Button(player.playing ? tr("Остановить", "Stop") : tr("Воспроизвести", "Play")) {
                        if player.playing { player.stop() } else { player.play() }
                    }
                    .buttonStyle(.borderedProminent)
                    if player.error {
                        Text(tr("Не удалось воспроизвести звук.", "Unable to play audio.")).foregroundStyle(.red)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 42)
                .frame(maxWidth: 700, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
#endif
