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
        @Published var retentionHours = 24 {
            didSet {
                guard !ClipboardSettings.allowedRetentionHours.contains(retentionHours) else {
                    onSettingsChange?(enabled, retentionHours)
                    return
                }
                retentionHours = 24
            }
        }
        @Published var message: String?
        /// Called when the user-level preference changes, so it can be persisted.
        var onSettingsChange: ((Bool, Int) -> Void)?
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
            onSettingsChange?(enabled, retentionHours)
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
                        Text(tr(
                            "История хранится только в памяти этого Mac. Включённый режим запоминается до выключения.",
                            "History stays in memory on this Mac only. Once enabled, the mode is remembered until you turn it off."
                        ))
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
        @Published private(set) var library: AtmosphereLibrary
        @Published var volume: Double {
            didSet {
                applyVolumes()
                persist()
            }
        }
        @Published var sleepMinutes: Int {
            didSet { persist() }
        }
        @Published private(set) var playing = false
        @Published private(set) var isLoading = false
        @Published var error = false

        private let storeURL: URL?
        private var players: [UUID: AVAudioPlayer] = [:]
        private var scopedURLs: [UUID: URL] = [:]
        private var loadingLayers = Set<UUID>()
        private var renderCache: [SoundKind: Data] = [:]
        private var loadToken = 0
        private var pendingPlay = false
        private var deadline: Date?
        private var isResetting = false
        private var saveGeneration = 0
        private var saveWork: DispatchWorkItem?
        private let renderQueue = DispatchQueue(label: "com.koika19.spog.atmosphere", qos: .userInitiated)

        init(storeURL: URL? = nil) {
            self.storeURL = storeURL
            let loaded = storeURL.map { AtmosphereLibraryStore.load(from: $0) } ?? AtmosphereLibrary()
            self.library = loaded
            self.volume = loaded.volume
            self.sleepMinutes = loaded.current.sleepMinutes
        }

        /// Built-in sound of the current mix (kept for compact players).
        var kind: SoundKind {
            library.current.primaryKind ?? .rain
        }

        var layers: [AtmosphereLayer] {
            library.current.layers
        }

        var savedMixes: [AtmosphereMix] {
            library.savedMixes
        }

        var canAddLayer: Bool {
            library.current.layers.count < AtmosphereMix.maxLayers
        }

        private func layerVolume(_ id: UUID) -> Double {
            library.current.layers.first(where: { $0.id == id })?.volume ?? 1
        }

        private func applyVolumes() {
            for (id, player) in players {
                player.volume = Float(volume * layerVolume(id))
            }
        }

        private func updateCurrent(_ body: (inout AtmosphereMix) -> Void) {
            var mix = library.current
            body(&mix)
            mix = mix.normalized()
            library.current = mix
        }

        private func persist() {
            guard let url = storeURL, !isResetting else { return }
            var snapshot = library
            snapshot.volume = min(max(volume, 0), 1)
            snapshot.current.sleepMinutes = min(max(sleepMinutes, 0), AtmosphereMix.maxSleepMinutes)
            saveGeneration += 1
            let generation = saveGeneration
            saveWork?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self, self.saveGeneration == generation else { return }
                try? AtmosphereLibraryStore.save(snapshot, to: url)
            }
            saveWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
        }

        func play() {
            let layers = library.current.layers
            error = false
            guard !layers.isEmpty else { return }
            loadToken += 1
            let token = loadToken
            pendingPlay = true
            stopPlayers()
            loadingLayers.removeAll()
            deadline = sleepMinutes > 0 ? Date().addingTimeInterval(Double(sleepMinutes) * 60) : nil

            for layer in layers {
                loadingLayers.insert(layer.id)
                if let kind = layer.kind {
                    if let data = renderCache[kind] {
                        loadingLayers.remove(layer.id)
                        startBuiltIn(data, layerID: layer.id, token: token)
                    } else {
                        renderQueue.async { [weak self] in
                            let data = SoundWAV.make(kind: kind)
                            DispatchQueue.main.async {
                                guard let self else { return }
                                if !data.isEmpty { self.renderCache[kind] = data }
                                guard self.loadToken == token, self.pendingPlay,
                                      let current = self.library.current.layers.first(where: { $0.id == layer.id }) else { return }
                                self.loadingLayers.remove(layer.id)
                                if data.isEmpty || current.kind != kind {
                                    self.refreshState()
                                } else {
                                    self.startBuiltIn(data, layerID: layer.id, token: token)
                                }
                            }
                        }
                    }
                } else if let bookmark = layer.bookmark {
                    renderQueue.async { [weak self] in
                        let url = LocalAudioBookmark.resolve(bookmark)
                        DispatchQueue.main.async {
                            guard let self else { return }
                            guard self.loadToken == token, self.pendingPlay,
                                  let current = self.library.current.layers.first(where: { $0.id == layer.id }) else { return }
                            self.loadingLayers.remove(layer.id)
                            guard let url else {
                                self.error = true
                                self.refreshState()
                                return
                            }
                            self.startLocal(url, layerID: layer.id, token: token)
                        }
                    }
                } else {
                    loadingLayers.remove(layer.id)
                }
            }
            refreshState()
        }

        private func startBuiltIn(_ data: Data, layerID: UUID, token: Int) {
            guard token == loadToken, pendingPlay else { return }
            do {
                let newPlayer = try AVAudioPlayer(data: data)
                newPlayer.numberOfLoops = -1
                newPlayer.volume = Float(volume * layerVolume(layerID))
                newPlayer.prepareToPlay()
                guard newPlayer.play() else {
                    error = true
                    refreshState()
                    return
                }
                players[layerID]?.stop()
                players[layerID] = newPlayer
                refreshState()
            } catch {
                self.error = true
                refreshState()
            }
        }

        private func startLocal(_ url: URL, layerID: UUID, token: Int) {
            guard token == loadToken, pendingPlay else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            do {
                let newPlayer = try AVAudioPlayer(contentsOf: url)
                newPlayer.numberOfLoops = -1
                newPlayer.volume = Float(volume * layerVolume(layerID))
                newPlayer.prepareToPlay()
                guard newPlayer.play() else {
                    if accessed { url.stopAccessingSecurityScopedResource() }
                    error = true
                    refreshState()
                    return
                }
                if let old = scopedURLs[layerID] {
                    old.stopAccessingSecurityScopedResource()
                }
                if accessed { scopedURLs[layerID] = url }
                players[layerID]?.stop()
                players[layerID] = newPlayer
                refreshState()
            } catch {
                if accessed { url.stopAccessingSecurityScopedResource() }
                self.error = true
                refreshState()
            }
        }

        private func refreshState() {
            guard pendingPlay else {
                playing = false
                isLoading = false
                return
            }
            playing = !players.isEmpty
            isLoading = !loadingLayers.isEmpty
            if loadingLayers.isEmpty && players.isEmpty {
                pendingPlay = false
                error = true
                deadline = nil
            }
        }

        private func stopPlayers() {
            for player in players.values {
                player.stop()
            }
            players.removeAll()
            for url in scopedURLs.values {
                url.stopAccessingSecurityScopedResource()
            }
            scopedURLs.removeAll()
        }

        func stop() {
            loadToken += 1
            pendingPlay = false
            stopPlayers()
            loadingLayers.removeAll()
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
            let wasActive = playing || isLoading
            error = false
            updateCurrent { mix in
                mix.layers = [AtmosphereLayer(kind: kind, volume: 1)]
                mix.name = ""
            }
            persist()
            if wasActive { play() }
        }

        func apply(kind: SoundKind, volume: Double, sleepMinutes: Int) {
            let wasActive = playing || isLoading
            self.volume = volume
            self.sleepMinutes = sleepMinutes
            updateCurrent { mix in
                mix.layers = [AtmosphereLayer(kind: kind, volume: 1)]
                mix.name = ""
                mix.sleepMinutes = sleepMinutes
            }
            persist()
            if wasActive { play() }
        }

        @discardableResult
        func addLayer(kind: SoundKind, volume: Double = 0.65) -> Bool {
            guard canAddLayer else { return false }
            guard !library.current.layers.contains(where: { $0.kind == kind }) else { return false }
            let layer = AtmosphereLayer(kind: kind, volume: volume)
            updateCurrent { mix in
                mix.layers.append(layer)
                mix.name = ""
            }
            persist()
            if playing || isLoading { play() }
            return true
        }

        @discardableResult
        func addLocalLayer(from url: URL) -> Bool {
            guard canAddLayer else { return false }
            guard LocalAudioBookmark.isSupported(url: url) else { return false }
            guard let bookmark = LocalAudioBookmark.make(from: url) else { return false }
            let layer = AtmosphereLayer(
                kind: nil,
                localName: LocalAudioBookmark.displayName(for: url),
                bookmark: bookmark,
                volume: 0.7
            )
            updateCurrent { mix in
                mix.layers.append(layer)
                mix.name = ""
            }
            persist()
            if playing || isLoading { play() }
            return true
        }

        func removeLayer(id: UUID) {
            guard library.current.layers.contains(where: { $0.id == id }) else { return }
            updateCurrent { $0.layers.removeAll { $0.id == id } }
            players[id]?.stop()
            players.removeValue(forKey: id)
            if let url = scopedURLs.removeValue(forKey: id) {
                url.stopAccessingSecurityScopedResource()
            }
            loadingLayers.remove(id)
            persist()
            if pendingPlay {
                if library.current.layers.isEmpty {
                    stop()
                } else {
                    refreshState()
                }
            }
        }

        func setLayerVolume(id: UUID, volume newValue: Double) {
            guard let index = library.current.layers.firstIndex(where: { $0.id == id }) else { return }
            library.current.layers[index].volume = min(max(newValue, 0), 1)
            players[id]?.volume = Float(volume * library.current.layers[index].volume)
            persist()
        }

        @discardableResult
        func saveCurrentMix(named rawName: String) -> Bool {
            var copy = library
            copy.current.sleepMinutes = min(max(sleepMinutes, 0), AtmosphereMix.maxSleepMinutes)
            guard copy.saveCurrent(named: rawName) else { return false }
            library = copy
            persist()
            return true
        }

        func applySavedMix(id: UUID) {
            guard let saved = library.savedMixes.first(where: { $0.id == id }) else { return }
            let wasActive = playing || isLoading
            error = false
            var mix = saved.normalized()
            // Fresh layer ids so active players never share ids with a previous apply.
            mix.layers = mix.layers.map { layer in
                var copy = layer
                copy.id = UUID()
                return copy
            }
            mix.id = UUID()
            library.current = mix
            sleepMinutes = mix.sleepMinutes
            persist()
            if wasActive { play() }
        }

        func deleteSavedMix(id: UUID) {
            var copy = library
            if copy.removeSavedMix(id: id) {
                library = copy
                persist()
            }
        }

        func updateTimer() {
            deadline = sleepMinutes > 0 && (playing || isLoading)
                ? Date().addingTimeInterval(Double(sleepMinutes) * 60)
                : nil
        }

        func tick() {
            if let deadline, Date() >= deadline { stop() }
        }

        /// Clears the saved library and current mix (used by "Delete all data").
        func reset() {
            isResetting = true
            stop()
            saveWork?.cancel()
            saveWork = nil
            saveGeneration += 1
            library = AtmosphereLibrary()
            volume = 0.35
            sleepMinutes = 0
            error = false
            isResetting = false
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
        @State private var mixName = ""
        @State private var mixMessage: String?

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
                    mixerCard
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

        private var activeTitle: String {
            if player.layers.count > 1 {
                return tr("Микс из \(player.layers.count) слоёв", "Mix of \(player.layers.count) layers")
            }
            if let layer = player.layers.first {
                if let kind = layer.kind { return title(kind) }
                return layer.localName ?? tr("Аудиофайл", "Audio file")
            }
            return tr("Тишина", "Silence")
        }

        private func layerIcon(_ layer: AtmosphereLayer) -> String {
            if let kind = layer.kind { return icon(kind) }
            return "music.note"
        }

        private func layerTint(_ layer: AtmosphereLayer) -> Color {
            if let kind = layer.kind { return tint(kind) }
            return .purple
        }

        private func layerTitle(_ layer: AtmosphereLayer) -> String {
            if let kind = layer.kind { return title(kind) }
            return layer.localName ?? tr("Аудиофайл", "Audio file")
        }

        private func addLocalAudioFile() {
            let panel = NSOpenPanel()
            panel.allowsMultipleSelection = false
            panel.canChooseDirectories = false
            panel.canChooseFiles = true
            panel.allowedContentTypes = [.audio]
            panel.prompt = tr("Добавить", "Add")
            panel.message = tr(
                "Выбери аудиофайл. Он останется на месте и не будет загружен в сеть.",
                "Choose an audio file. It stays in place and is never uploaded."
            )
            if panel.runModal() == .OK, let url = panel.url {
                if player.addLocalLayer(from: url) {
                    mixMessage = tr("Файл добавлен в микс", "File added to the mix")
                } else {
                    mixMessage = tr("Не удалось добавить файл: проверь формат или лимит слоёв.", "Could not add the file: check the format or layer limit.")
                }
            }
        }

        private func saveMix() {
            let name = mixName.trimmingCharacters(in: .whitespacesAndNewlines)
            if player.saveCurrentMix(named: name) {
                mixMessage = tr("Набор сохранён", "Mix saved")
                mixName = name
            } else {
                mixMessage = tr("Введи название набора и добавь хотя бы один слой.", "Enter a mix name and add at least one layer.")
            }
        }

        private var mixerCard: some View {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "slider.vertical.3")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                    Text(tr("Микшер", "Mixer"))
                        .font(.system(size: 13.5, weight: .semibold))
                    Text(tr("до \(AtmosphereMix.maxLayers) слоёв одновременно", "up to \(AtmosphereMix.maxLayers) layers at once"))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Text("\(player.layers.count)/\(AtmosphereMix.maxLayers)")
                        .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Group {
                    if player.layers.isEmpty {
                        Text(tr("Слоёв пока нет — добавь звук или свой файл.", "No layers yet — add a sound or your own file."))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .transition(.opacity)
                    } else {
                        VStack(spacing: 7) {
                            ForEach(player.layers) { layer in
                                layerRow(layer)
                                    .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                    }
                }
                .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85), value: player.layers.map(\.id))
                HStack(spacing: 8) {
                    Menu {
                        ForEach(SoundKind.allCases, id: \.self) { kind in
                            Button(title(kind)) {
                                _ = player.addLayer(kind: kind)
                            }
                            .disabled(player.layers.contains(where: { $0.kind == kind }) || !player.canAddLayer)
                        }
                    } label: {
                        Label(tr("Добавить слой", "Add layer"), systemImage: "plus")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .disabled(!player.canAddLayer)

                    Button {
                        addLocalAudioFile()
                    } label: {
                        Label(tr("Свой файл…", "Local file…"), systemImage: "folder.badge.plus")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .disabled(!player.canAddLayer)
                    .help(tr("MP3, M4A, WAV, AIFF, FLAC, CAF — файл не копируется и не загружается", "MP3, M4A, WAV, AIFF, FLAC, CAF — file is not copied or uploaded"))

                    if let mixMessage {
                        Text(mixMessage)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                Divider()
                HStack(spacing: 8) {
                    TextField(tr("Название набора", "Mix name"), text: $mixName)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .frame(maxWidth: 220)
                        .onSubmit { saveMix() }
                    Button(tr("Сохранить набор", "Save mix")) {
                        saveMix()
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .disabled(mixName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || player.layers.isEmpty)
                    Spacer(minLength: 0)
                }
                if !player.savedMixes.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(player.savedMixes) { mix in
                                HStack(spacing: 5) {
                                    Button {
                                        player.applySavedMix(id: mix.id)
                                        if !(player.playing || player.isLoading) { player.play() }
                                        mixName = mix.name
                                        mixMessage = tr("Набор применён", "Mix applied")
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: mix.layers.first.map { layerIcon($0) } ?? "music.note")
                                                .font(.system(size: 10.5, weight: .semibold))
                                                .foregroundStyle(Color.accentColor)
                                            Text(mix.name)
                                                .font(.system(size: 11.5, weight: .semibold))
                                            Text("\(mix.layers.count)")
                                                .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                                                .foregroundStyle(.tertiary)
                                        }
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 5)
                                        .background(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .fill(Color.primary.opacity(0.055))
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    .help(tr("Применить набор", "Apply mix"))
                                    Button {
                                        player.deleteSavedMix(id: mix.id)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundStyle(.tertiary)
                                            .frame(width: 16, height: 16)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .help(tr("Удалить набор", "Delete mix"))
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor).opacity(0.6), lineWidth: 1)
            )
        }

        private func layerRow(_ layer: AtmosphereLayer) -> some View {
            HStack(spacing: 10) {
                IconTile(systemImage: layerIcon(layer), tint: layerTint(layer), size: 28, cornerRadius: 8)
                VStack(alignment: .leading, spacing: 1) {
                    Text(layerTitle(layer))
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                    Text(layer.isLocal ? tr("Локальный файл", "Local file") : tr("Генератор Spog", "Spog generator"))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Slider(
                    value: Binding(
                        get: { layer.volume },
                        set: { player.setLayerVolume(id: layer.id, volume: $0) }
                    ),
                    in: 0...1
                )
                .frame(width: 120)
                .controlSize(.small)
                Text("\(Int(layer.volume * 100))%")
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 34, alignment: .trailing)
                Button {
                    player.removeLayer(id: layer.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(tr("Убрать слой", "Remove layer"))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.primary.opacity(0.035))
            )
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
                    Text(activeTitle)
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
