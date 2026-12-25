import Foundation
#if canImport(SwiftUI)
import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SpogMacCore

/// Local-only video trimming. The source file is read once, never modified and
/// never sent over the network; the user picks the destination explicitly in a
/// save panel.
struct VideoToolsView: View {
    let accent: Color
    let language: AppLanguage

    @State private var sourceURL: URL?
    @State private var sourceInfo: VideoInfo?
    @State private var sourceBytes: Int?

    @State private var startSeconds: Double = 0
    @State private var endSeconds: Double = 0
    @State private var preset: VideoTrimPreset = .highestQuality

    @State private var isLoading = false
    @State private var isExporting = false
    @State private var successMessage: String?
    @State private var errorMessage: String?

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    private var duration: Double {
        sourceInfo?.duration ?? 0
    }

    private var trim: VideoTrim? {
        guard sourceInfo != nil else { return nil }
        return try? VideoTool.validateTrim(start: startSeconds, end: endSeconds, assetDuration: duration)
    }

    private var isBusy: Bool {
        isLoading || isExporting
    }

    private var isReadyToExport: Bool {
        sourceURL != nil && trim != nil && !isBusy
    }

    private var startBinding: Binding<Double> {
        Binding(
            get: { startSeconds },
            set: { newValue in
                let maxStart = max(0, duration - VideoTool.minimumClipDuration)
                let clamped = min(max(newValue, 0), maxStart)
                startSeconds = clamped
                if endSeconds - clamped < VideoTool.minimumClipDuration {
                    endSeconds = min(duration, clamped + VideoTool.minimumClipDuration)
                }
            }
        )
    }

    private var endBinding: Binding<Double> {
        Binding(
            get: { endSeconds },
            set: { newValue in
                let minimumEnd = min(duration, VideoTool.minimumClipDuration)
                let clamped = min(max(newValue, minimumEnd), duration)
                endSeconds = clamped
                if clamped - startSeconds < VideoTool.minimumClipDuration {
                    startSeconds = max(0, clamped - VideoTool.minimumClipDuration)
                }
            }
        )
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header

                if let successMessage {
                    statusBanner(successMessage, icon: "checkmark.circle.fill", tint: SpogTheme.positive)
                }
                if let errorMessage {
                    statusBanner(errorMessage, icon: "exclamationmark.triangle.fill", tint: SpogTheme.danger)
                }

                sourceCard

                if let info = sourceInfo {
                    HStack(alignment: .top, spacing: 16) {
                        timelineCard(info)
                        settingsCard
                    }
                } else {
                    privacyCard
                }
            }
            .padding(28)
            .frame(maxWidth: 900, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(tr("Видео", "Video"))
                .font(.system(size: 28, weight: .bold))
                .tracking(-0.6)
            Text(tr(
                "Обрезка начала и конца. Оригинал не меняется, файлы никуда не отправляются.",
                "Trim the start and end. The original stays untouched and files never leave your Mac."
            ))
            .font(.system(size: 13.5))
            .foregroundStyle(.secondary)
        }
    }

    private func statusBanner(_ text: String, icon: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 12.5, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(tint.opacity(0.22), lineWidth: 0.75)
        )
    }

    // MARK: - Source

    private var sourceCard: some View {
        HStack(spacing: 12) {
            IconTile(
                systemImage: sourceInfo == nil ? "film.stack" : "film.fill",
                tint: accent,
                size: 38,
                cornerRadius: 11
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(sourceURL?.lastPathComponent ?? tr("Видео не выбрано", "No video selected"))
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                if let info = sourceInfo {
                    Text(sourceSummary(info))
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else if isLoading {
                    Text(tr("Читаю видео…", "Reading video…"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                } else {
                    Text(tr("MP4, MOV или M4V до 2 ГБ и 4 часов", "MP4, MOV or M4V up to 2 GB and 4 hours"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if sourceURL != nil {
                Button(tr("Сбросить", "Clear")) {
                    clearSource()
                }
                .buttonStyle(SoftPillButtonStyle())
                .disabled(isBusy)
            }
            Button(tr("Выбрать видео…", "Choose video…")) {
                chooseSource()
            }
            .buttonStyle(PrimaryPillButtonStyle(tint: accent))
            .disabled(isBusy)
        }
        .glassCard(padding: 14, radius: 14)
    }

    private func sourceSummary(_ info: VideoInfo) -> String {
        var parts: [String] = [timeString(info.duration)]
        if let dimensions = info.dimensions {
            parts.append("\(dimensions.width) × \(dimensions.height)")
        }
        parts.append(info.hasAudio ? tr("со звуком", "with audio") : tr("без звука", "no audio"))
        if let sourceBytes {
            parts.append(formattedBytes(sourceBytes))
        }
        return parts.joined(separator: " · ")
    }

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            privacyPoint(
                "lock.shield.fill",
                tr("Обработка идёт только на этом Mac, без сети и без аккаунта.", "Processing happens only on this Mac, with no network or account.")
            )
            privacyPoint(
                "doc.badge.arrow.up",
                tr("Исходный файл не перезаписывается: результат сохраняется в новый файл.", "The source file is never overwritten: the result is saved as a new file.")
            )
            privacyPoint(
                "scissors",
                tr("Можно оставить фрагмент короче исходного: от 0,5 секунды.", "You can keep a fragment shorter than the source: from 0.5 seconds.")
            )
            privacyPoint(
                "tag.slash.fill",
                tr("Название и геолокация из исходника не переносятся в результат.", "Title and location metadata from the source are not carried over.")
            )
        }
        .glassCard(padding: 16, radius: 14)
    }

    private func privacyPoint(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 18)
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Trim timeline

    private func timelineCard(_ info: VideoInfo) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Text(tr("Фрагмент", "Fragment").uppercased())
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(0.9)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text(tr("Длительность \(timeString(info.duration))", "Duration \(timeString(info.duration))"))
                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            trimBar

            labeled(tr("Начало", "Start")) {
                HStack(spacing: 10) {
                    Slider(
                        value: startBinding,
                        in: 0...max(duration - VideoTool.minimumClipDuration, 0.0001)
                    )
                    .controlSize(.small)
                    .disabled(isBusy)
                    Text(timeString(startSeconds))
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.primary)
                        .frame(width: 54, alignment: .trailing)
                }
            }

            labeled(tr("Конец", "End")) {
                HStack(spacing: 10) {
                    Slider(
                        value: endBinding,
                        in: min(VideoTool.minimumClipDuration, duration)...max(duration, 0.0001)
                    )
                    .controlSize(.small)
                    .disabled(isBusy)
                    Text(timeString(endSeconds))
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.primary)
                        .frame(width: 54, alignment: .trailing)
                }
            }

            if let trim {
                HStack(spacing: 8) {
                    Image(systemName: "scissors")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(accent)
                    Text(tr(
                        "Останется \(timeString(trim.duration)): с \(timeString(trim.start)) по \(timeString(trim.end)).",
                        "Kept: \(timeString(trim.duration)), from \(timeString(trim.start)) to \(timeString(trim.end))."
                    ))
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    Spacer(minLength: 0)
                }
                .padding(9)
                .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                Text(tr(
                    "Фрагмент должен быть не короче 0,5 секунды.",
                    "The fragment must be at least 0.5 seconds long."
                ))
                .font(.system(size: 11))
                .foregroundStyle(SpogTheme.danger)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .glassCard(padding: 16, radius: 14)
    }

    /// Simple proportional bar showing the kept region along the whole video.
    private var trimBar: some View {
        GeometryReader { geometry in
            let total = max(duration, 0.0001)
            let width = geometry.size.width
            let startFraction = min(max(startSeconds / total, 0), 1)
            let endFraction = min(max(endSeconds / total, 0), 1)
            let barWidth = max(width * (endFraction - startFraction), 6)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(0.07))
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.75), accent.opacity(0.45)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: barWidth)
                    .offset(x: width * startFraction)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
            )
        }
        .frame(height: 34)
        .accessibilityLabel(tr("Выбранный фрагмент", "Selected fragment"))
    }

    // MARK: - Settings and export

    private var settingsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            labeled(tr("Качество", "Quality")) {
                VStack(alignment: .leading, spacing: 7) {
                    PillSegmentedControl(
                        options: VideoTrimPreset.allCases.map { item in
                            PillSegment(value: item, title: item.displayTitle(for: language))
                        },
                        selection: $preset,
                        tint: accent
                    )
                    .disabled(isBusy)
                    Text(preset.detailTitle(for: language))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }

            if let trim {
                VStack(alignment: .leading, spacing: 7) {
                    resultRow(
                        tr("Длительность", "Duration"),
                        timeString(trim.duration)
                    )
                    resultRow(
                        tr("Режим", "Mode"),
                        preset.isLossless
                            ? tr("Без перекодирования, MOV", "No re-encode, MOV")
                            : tr("Перекодирование, MP4", "Re-encode, MP4")
                    )
                }
                .padding(10)
                .background(accent.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            Text(tr(
                "«Без кодирования» быстрее и не теряет качество, но границы могут сдвинуться к ближайшему ключевому кадру. MP4 с перекодированием точнее по времени.",
                "Passthrough is faster and keeps quality untouched, but cut points may snap to the nearest keyframe. Re-encoded MP4 follows the chosen times more closely."
            ))
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button {
                    exportVideo()
                } label: {
                    HStack(spacing: 6) {
                        if isExporting {
                            ProgressView()
                                .controlSize(.mini)
                        } else {
                            Image(systemName: "square.and.arrow.down")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        Text(isExporting ? tr("Обрезаю…", "Trimming…") : tr("Сохранить фрагмент…", "Save fragment…"))
                    }
                }
                .buttonStyle(PrimaryPillButtonStyle(tint: accent))
                .disabled(!isReadyToExport)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .glassCard(padding: 16, radius: 14)
    }

    private func resultRow(_ title: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Text(value)
                .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
    }

    private func labeled<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title.uppercased())
                .font(.system(size: 9.5, weight: .bold))
                .tracking(0.9)
                .foregroundStyle(.secondary)
            content()
        }
    }

    // MARK: - Actions

    private func chooseSource() {
        let panel = NSOpenPanel()
        panel.title = tr("Выбрать видео", "Choose a video")
        panel.allowedContentTypes = VideoTool.readableContentTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            loadSource(url)
        }
    }

    private func loadSource(_ url: URL) {
        successMessage = nil
        errorMessage = nil
        isLoading = true
        Task { @MainActor in
            do {
                let info = try await VideoTool.inspect(url: url)
                let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize
                sourceURL = url
                sourceInfo = info
                sourceBytes = bytes
                startSeconds = 0
                endSeconds = info.duration
                preset = .highestQuality
            } catch {
                clearSource()
                errorMessage = errorDescription(error)
            }
            isLoading = false
        }
    }

    private func clearSource() {
        sourceURL = nil
        sourceInfo = nil
        sourceBytes = nil
        startSeconds = 0
        endSeconds = 0
        successMessage = nil
        errorMessage = nil
    }

    private func exportVideo() {
        guard let sourceURL, let parsedTrim = self.trim else { return }
        errorMessage = nil
        successMessage = nil

        let options = VideoExportOptions(trim: parsedTrim, preset: preset)
        let baseName = sourceURL.deletingPathExtension().lastPathComponent
        let panel = NSSavePanel()
        panel.title = tr("Сохранить фрагмент", "Save fragment")
        panel.allowedContentTypes = [preset.contentType]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "\(baseName)-trimmed.\(preset.fileExtension)"
        panel.begin { response in
            guard response == .OK, let destination = panel.url else { return }
            isExporting = true
            Task { @MainActor in
                do {
                    let result = try await VideoTool.export(sourceURL: sourceURL, to: destination, options: options)
                    successMessage = tr(
                        "Сохранено: \(destination.lastPathComponent) — \(timeString(result.duration)), \(formattedBytes(result.byteCount)).",
                        "Saved: \(destination.lastPathComponent) — \(timeString(result.duration)), \(formattedBytes(result.byteCount))."
                    )
                } catch {
                    errorMessage = errorDescription(error)
                }
                isExporting = false
            }
        }
    }

    private func timeString(_ seconds: Double) -> String {
        let clamped = max(0, seconds.isFinite ? seconds : 0)
        let totalTenths = Int((clamped * 10).rounded())
        let tenths = totalTenths % 10
        let totalSeconds = totalTenths / 10
        let secs = totalSeconds % 60
        let minutes = (totalSeconds / 60) % 60
        let hours = totalSeconds / 3600
        if hours > 0 {
            return "\(hours):\(String(format: "%02d:%02d", minutes, secs)).\(tenths)"
        }
        return "\(minutes):\(String(format: "%02d", secs)).\(tenths)"
    }

    private func formattedBytes(_ bytes: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }

    private func errorDescription(_ error: Error) -> String {
        guard let toolError = error as? VideoToolError else {
            return tr("Не удалось обработать видео.", "Could not process the video.")
        }
        switch toolError {
        case .fileTooLarge:
            return tr("Файл больше 2 ГБ — выберите видео поменьше.", "The file is larger than 2 GB — choose a smaller video.")
        case .unsupportedType:
            return tr("Этот формат не поддерживается. Подойдут MP4, MOV и M4V.", "This format is not supported. Use MP4, MOV or M4V.")
        case .invalidVideo:
            return tr("Не удалось прочитать видео.", "The video could not be read.")
        case .tooLong:
            return tr("Видео длиннее 4 часов — выберите файл короче.", "The video is longer than 4 hours — choose a shorter file.")
        case .invalidRange:
            return tr("Выберите фрагмент не короче 0,5 секунды.", "Choose a fragment at least 0.5 seconds long.")
        case .invalidOutput:
            return tr("Не удалось подготовить файл результата.", "Could not prepare the output file.")
        case .exportFailed:
            return tr("Не удалось обрезать видео: возможно, этот кодек не поддерживается системным экспортом.", "Could not trim the video: the system exporter may not support this codec.")
        case .writeFailed:
            return tr("Не удалось сохранить файл. Проверьте папку и имя.", "Could not save the file. Check the folder and name.")
        }
    }
}
#endif
