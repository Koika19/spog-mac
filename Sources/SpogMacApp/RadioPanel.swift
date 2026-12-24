import Foundation
#if canImport(SwiftUI)
import SwiftUI
import AVFoundation
import Combine
import SpogMacCore

/// Streams the curated Spog radio catalog with AVPlayer.
/// Nothing starts until the user presses play; only the chosen track URL is
/// requested from incompetech.com. Station/track/volume/sleep choices persist
/// through `onSettingsChange` (debounced while dragging the volume slider).
final class RadioPlayer: ObservableObject {
    @Published private(set) var playlist: RadioPlaylist
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var sleepRemaining: Int?
    @Published var volume: Double {
        didSet {
            let clamped = min(max(volume.isFinite ? volume : 0.7, 0), 1)
            if clamped != volume {
                volume = clamped
                return
            }
            avPlayer?.volume = Float(clamped)
            schedulePersist()
        }
    }
    @Published var sleepMinutes: Int {
        didSet {
            guard !RadioSettings.sleepOptions.contains(sleepMinutes) else {
                updateSleepDeadline()
                schedulePersist()
                return
            }
            sleepMinutes = 0
        }
    }

    var onSettingsChange: ((RadioSettings) -> Void)?
    var language: AppLanguage = .current

    private var avPlayer: AVPlayer?
    private var currentItem: AVPlayerItem?
    private var statusObservation: NSKeyValueObservation?
    private var itemObservers: [NSObjectProtocol] = []
    private var timeoutWork: DispatchWorkItem?
    private var sleepDeadline: Date?
    private var persistWork: DispatchWorkItem?
    private var isResetting = false

    init(settings: RadioSettings = RadioSettings()) {
        self.playlist = RadioPlaylist(station: settings.station, index: settings.trackIndex)
        self.volume = settings.volume
        self.sleepMinutes = settings.sleepMinutes
    }

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    var currentTrack: RadioTrack? {
        playlist.currentTrack
    }

    var isActive: Bool {
        isPlaying || isLoading
    }

    /// Text for the sleep timer chip, e.g. "12:34" or nil when off.
    var sleepRemainingText: String? {
        guard let sleepRemaining, sleepRemaining > 0 else { return nil }
        return String(format: "%02d:%02d", sleepRemaining / 60, sleepRemaining % 60)
    }

    // MARK: Transport

    func togglePlayPause() {
        if isActive {
            pause()
        } else {
            play()
        }
    }

    func play() {
        guard let track = playlist.currentTrack, let url = track.url else {
            fail(tr("Не удалось найти трек.", "Could not find the track."))
            return
        }
        clearItem()
        errorMessage = nil
        let item = AVPlayerItem(url: url)
        let player = avPlayer ?? AVPlayer()
        player.automaticallyWaitsToMinimizeStalling = true
        player.volume = Float(volume)
        player.replaceCurrentItem(with: item)
        avPlayer = player
        currentItem = item
        isLoading = true
        isPlaying = true
        observe(item: item)
        player.play()
        updateSleepDeadline()
        let work = DispatchWorkItem { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.isLoading, self.currentItem === item else { return }
                self.fail(self.tr(
                    "Трек не загрузился. Проверь подключение к интернету и попробуй ещё раз.",
                    "The track did not load. Check your internet connection and try again."
                ))
            }
        }
        timeoutWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: work)
    }

    func pause() {
        avPlayer?.pause()
        timeoutWork?.cancel()
        timeoutWork = nil
        isLoading = false
        isPlaying = false
        sleepDeadline = nil
        sleepRemaining = nil
    }

    func stop() {
        clearItem()
        avPlayer?.pause()
        avPlayer?.replaceCurrentItem(with: nil)
        avPlayer = nil
        timeoutWork?.cancel()
        timeoutWork = nil
        isLoading = false
        isPlaying = false
        sleepDeadline = nil
        sleepRemaining = nil
    }

    func selectStation(_ station: RadioStation) {
        guard station != playlist.station else { return }
        let wasActive = isActive
        if wasActive {
            avPlayer?.pause()
        }
        clearItem()
        playlist.selectStation(station)
        errorMessage = nil
        schedulePersist(immediate: true)
        if wasActive {
            play()
        } else {
            isLoading = false
            isPlaying = false
            sleepDeadline = nil
            sleepRemaining = nil
        }
    }

    func selectTrack(at index: Int) {
        guard index != playlist.index, playlist.selectTrack(at: index) else { return }
        errorMessage = nil
        schedulePersist(immediate: true)
        if isActive {
            play()
        }
    }

    func next() {
        guard playlist.next() != nil else { return }
        errorMessage = nil
        schedulePersist(immediate: true)
        if isActive {
            play()
        }
    }

    func previous() {
        guard playlist.previous() != nil else { return }
        errorMessage = nil
        schedulePersist(immediate: true)
        if isActive {
            play()
        }
    }

    // MARK: Sleep timer

    private func updateSleepDeadline() {
        guard sleepMinutes > 0, isActive else {
            sleepDeadline = nil
            sleepRemaining = nil
            return
        }
        sleepDeadline = Date().addingTimeInterval(Double(sleepMinutes) * 60)
        sleepRemaining = sleepMinutes * 60
    }

    /// Called once a second from the app timer.
    func tick() {
        guard let sleepDeadline else { return }
        let remaining = Int(sleepDeadline.timeIntervalSinceNow.rounded(.up))
        if remaining <= 0 {
            stop()
        } else if remaining != sleepRemaining {
            sleepRemaining = remaining
        }
    }

    // MARK: Playback observation

    private func observe(item: AVPlayerItem) {
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] observed, _ in
            DispatchQueue.main.async {
                guard let self, self.currentItem === observed else { return }
                switch observed.status {
                case .readyToPlay:
                    self.timeoutWork?.cancel()
                    self.timeoutWork = nil
                    self.isLoading = false
                case .failed:
                    self.fail(self.tr(
                        "Не удалось включить трек. Проверь подключение к интернету и попробуй ещё раз.",
                        "Could not play the track. Check your internet connection and try again."
                    ))
                case .unknown:
                    break
                @unknown default:
                    break
                }
            }
        }
        let center = NotificationCenter.default
        itemObservers.append(center.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, self.currentItem === item else { return }
                self.handleTrackFinished()
            }
        })
        itemObservers.append(center.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, self.currentItem === item else { return }
                self.fail(self.tr(
                    "Воспроизведение прервалось. Проверь подключение к интернету.",
                    "Playback was interrupted. Check your internet connection."
                ))
            }
        })
    }

    private func handleTrackFinished() {
        guard playlist.advanceAfterFinish() != nil else { return }
        schedulePersist(immediate: true)
        if isPlaying || isLoading {
            play()
        }
    }

    private func clearItem() {
        statusObservation?.invalidate()
        statusObservation = nil
        for observer in itemObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        itemObservers.removeAll()
        currentItem = nil
    }

    private func fail(_ message: String) {
        timeoutWork?.cancel()
        timeoutWork = nil
        avPlayer?.pause()
        clearItem()
        avPlayer?.replaceCurrentItem(with: nil)
        avPlayer = nil
        isLoading = false
        isPlaying = false
        sleepDeadline = nil
        sleepRemaining = nil
        errorMessage = message
    }

    // MARK: Persistence

    private var snapshot: RadioSettings {
        RadioSettings(
            station: playlist.station,
            trackIndex: playlist.index,
            volume: volume,
            sleepMinutes: sleepMinutes
        )
    }

    private func schedulePersist(immediate: Bool = false) {
        guard !isResetting else { return }
        persistWork?.cancel()
        persistWork = nil
        guard !immediate else {
            onSettingsChange?(snapshot)
            return
        }
        let work = DispatchWorkItem { [weak self] in
            DispatchQueue.main.async {
                guard let self else { return }
                self.persistWork = nil
                self.onSettingsChange?(self.snapshot)
            }
        }
        persistWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    /// Stops playback and clears saved preferences (used by "Delete all data").
    func reset() {
        isResetting = true
        persistWork?.cancel()
        persistWork = nil
        stop()
        playlist = RadioPlaylist()
        volume = 0.7
        sleepMinutes = 0
        errorMessage = nil
        isResetting = false
    }
}

// MARK: - Panel

private struct RadioStationTint {
    static func color(_ station: RadioStation) -> Color {
        switch station {
        case .study: return Color(red: 0.28, green: 0.52, blue: 0.88)
        case .work: return Color(red: 0.14, green: 0.62, blue: 0.52)
        case .coding: return Color(red: 0.48, green: 0.40, blue: 0.88)
        case .chill: return Color(red: 0.34, green: 0.36, blue: 0.72)
        case .upbeat: return Color(red: 0.94, green: 0.52, blue: 0.20)
        }
    }
}

private struct RadioBars: View {
    let isPlaying: Bool
    let tint: Color
    let reduceMotion: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !isPlaying || reduceMotion)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let count = 18
                let gap: CGFloat = 3.5
                let width = max(2, (size.width - gap * CGFloat(count - 1)) / CGFloat(count))
                for index in 0..<count {
                    let phase = Double(index) * 0.63
                    let waveA = sin(time * 2.6 + phase) * 0.5 + 0.5
                    let waveB = sin(time * 1.4 + phase * 1.8) * 0.5 + 0.5
                    let energy = waveA * 0.6 + waveB * 0.4
                    let amplitude = isPlaying ? (0.26 + energy * 0.74) : 0.16
                    let height = max(3, size.height * CGFloat(amplitude))
                    let rect = CGRect(
                        x: CGFloat(index) * (width + gap),
                        y: (size.height - height) / 2,
                        width: width,
                        height: height
                    )
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: width / 2),
                        with: .color(.white.opacity(isPlaying ? 0.9 : 0.4))
                    )
                }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: isPlaying)
        .accessibilityHidden(true)
    }
}

struct RadioPanel: View {
    @ObservedObject var player: RadioPlayer
    let language: AppLanguage
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveringTrack: String?

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    private var station: RadioStation { player.playlist.station }
    private var tint: Color { RadioStationTint.color(station) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(tr("Радио", "Radio"))
                        .font(.system(size: 25, weight: .bold))
                    Text(tr(
                        "Онлайн-музыка без регистрации: 5 станций по 6 треков. Играет только по нажатию.",
                        "Online music with no sign-up: 5 stations of 6 tracks. Plays only when you press play."
                    ))
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                }

                nowPlayingCard
                stationsCard
                tracksCard
                attributionCard
            }
            .padding(.horizontal, 28)
            .padding(.top, 42)
            .padding(.bottom, 32)
            .frame(maxWidth: 960, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var statusText: String {
        if player.isLoading {
            return tr("Загружаю трек…", "Loading track…")
        }
        if player.isPlaying {
            return tr("Играет", "Playing")
        }
        return tr("Пауза", "Paused")
    }

    private var nowPlayingCard: some View {
        let track = player.currentTrack
        let activeTint = tint
        return HStack(alignment: .center, spacing: 20) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [activeTint, activeTint.opacity(0.55)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                VStack(spacing: 12) {
                    Image(systemName: station.iconName)
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.95))
                    RadioBars(isPlaying: player.isPlaying && !player.isLoading, tint: activeTint, reduceMotion: reduceMotion)
                        .frame(width: 76, height: 26)
                }
            }
            .frame(width: 132, height: 132)
            .shadow(color: activeTint.opacity(player.isPlaying ? 0.35 : 0.12), radius: 14, y: 6)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: player.isPlaying)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Label(station.title(for: language), systemImage: station.iconName)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(activeTint)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(activeTint.opacity(0.12), in: Capsule())
                    Text(statusText)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(player.isActive ? activeTint : Color.secondary)
                }

                Text(track?.title ?? tr("Нет трека", "No track"))
                    .font(.system(size: 22, weight: .bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(track?.artist ?? RadioCatalog.artist)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if let error = player.errorMessage {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }

                controlsRow
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.6), lineWidth: 1)
        )
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: player.errorMessage)
    }

    private var controlsRow: some View {
        HStack(spacing: 10) {
            roundControl("backward.fill", help: tr("Предыдущий трек", "Previous track"), size: 30) {
                player.previous()
            }
            Button {
                player.togglePlayPause()
            } label: {
                ZStack {
                    Circle()
                        .fill(tint)
                        .frame(width: 44, height: 44)
                    if player.isLoading {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .offset(x: player.isPlaying ? 0 : 1.5)
                    }
                }
            }
            .buttonStyle(PressScaleButtonStyle())
            .help(player.isActive ? tr("Пауза", "Pause") : tr("Играть", "Play"))
            .accessibilityLabel(player.isActive ? tr("Пауза", "Pause") : tr("Играть", "Play"))

            roundControl("forward.fill", help: tr("Следующий трек", "Next track"), size: 30) {
                player.next()
            }

            Divider()
                .frame(height: 22)
                .padding(.horizontal, 2)

            Image(systemName: "speaker.fill")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            Slider(value: $player.volume, in: 0...1)
                .controlSize(.small)
                .frame(width: 96)
                .accessibilityLabel(tr("Громкость", "Volume"))
            Image(systemName: "speaker.wave.3.fill")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)

            Spacer(minLength: 4)

            SleepMenu(player: player, language: language)
        }
    }

    private func roundControl(_ icon: String, help: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(.primary.opacity(0.85))
                .frame(width: size, height: size)
                .background(Color.primary.opacity(0.07), in: Circle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .help(help)
        .accessibilityLabel(help)
    }

    private var stationsCard: some View {
        let activeTint = tint
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(tr("Станции", "Stations"))
                    .font(.system(size: 13.5, weight: .semibold))
                Text(station.subtitle(for: language))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(RadioStation.allCases) { item in
                        let selected = item == station
                        Button {
                            player.selectStation(item)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: item.iconName)
                                    .font(.system(size: 11, weight: .semibold))
                                Text(item.title(for: language))
                                    .font(.system(size: 12, weight: selected ? .semibold : .medium))
                            }
                            .foregroundStyle(selected ? activeTint : Color.primary.opacity(0.82))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(selected ? activeTint.opacity(0.14) : Color.primary.opacity(0.05))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(selected ? activeTint.opacity(0.35) : Color.clear, lineWidth: 1)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 1)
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

    private var tracksCard: some View {
        let tracks = player.playlist.tracks
        let activeTint = tint
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(tr("Треки станции", "Station tracks"))
                    .font(.system(size: 13.5, weight: .semibold))
                Text("\(tracks.count)")
                    .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            VStack(spacing: 2) {
                ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                    let isCurrent = index == player.playlist.index
                    let hovered = hoveringTrack == track.id
                    Button {
                        player.selectTrack(at: index)
                        if !player.isActive {
                            player.play()
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Group {
                                if isCurrent && player.isActive {
                                    Image(systemName: "speaker.wave.2.fill")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(activeTint)
                                } else {
                                    Text("\(index + 1)")
                                        .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(width: 20)
                            Text(track.title)
                                .font(.system(size: 12.5, weight: isCurrent ? .semibold : .regular))
                                .foregroundStyle(isCurrent ? activeTint : Color.primary)
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Text(track.artist)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isCurrent ? activeTint.opacity(0.10) : (hovered ? Color.primary.opacity(0.04) : Color.clear))
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .onHover { inside in
                        if inside {
                            hoveringTrack = track.id
                        } else if hoveringTrack == track.id {
                            hoveringTrack = nil
                        }
                    }
                    .accessibilityLabel(tr("Включить «\(track.title)»", "Play “\(track.title)”"))
                    .accessibilityAddTraits(isCurrent ? .isSelected : [])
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

    private var attributionCard: some View {
        let track = player.currentTrack
        let title = track?.title ?? RadioCatalog.artist
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 5) {
                    Text(tr(
                        "Трек «\(title)» — \(RadioCatalog.artist) (incompetech.com), лицензия \(RadioCatalog.licenseName).",
                        "Track “\(title)” by \(RadioCatalog.artist) (incompetech.com), licensed under \(RadioCatalog.licenseName)."
                    ))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 14) {
                        Link(destination: RadioCatalog.licenseURL) {
                            Label(RadioCatalog.licenseName, systemImage: "link")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        Link(destination: RadioCatalog.sourceURL) {
                            Label("incompetech.com", systemImage: "link")
                                .font(.system(size: 11, weight: .semibold))
                        }
                    }
                    Text(tr(
                        "Поток идёт с incompetech.com и требует интернет. Приложение отправляет только запрос трека — без аккаунта, аналитики и истории прослушивания.",
                        "Audio streams from incompetech.com and needs the internet. The app sends only the track request — no account, analytics or listening history."
                    ))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.03))
        )
    }
}

private struct SleepMenu: View {
    @ObservedObject var player: RadioPlayer
    let language: AppLanguage

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    private func label(_ minutes: Int) -> String {
        switch minutes {
        case 0: return tr("Выкл", "Off")
        case 60: return tr("60 мин", "60 min")
        default: return tr("\(minutes) мин", "\(minutes) min")
        }
    }

    var body: some View {
        Menu {
            ForEach(RadioSettings.sleepOptions, id: \.self) { minutes in
                Button {
                    player.sleepMinutes = minutes
                } label: {
                    if player.sleepMinutes == minutes {
                        Label(label(minutes), systemImage: "checkmark")
                    } else {
                        Text(label(minutes))
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "moon.zzz")
                    .font(.system(size: 10.5, weight: .semibold))
                Text(player.sleepRemainingText.map { tr("Сон \($0)", "Sleep \($0)") } ?? tr("Таймер сна", "Sleep timer"))
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
            }
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help(tr("Остановить музыку через заданное время", "Stop the music after the selected time"))
    }
}
#endif
