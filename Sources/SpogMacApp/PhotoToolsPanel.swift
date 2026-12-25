import Foundation
#if canImport(SwiftUI)
import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SpogMacCore

/// Local-only photo crop and resize. The source file is read once, never
/// modified and never sent over the network; the user picks the destination
/// explicitly in a save panel.
struct PhotoToolsView: View {
    let accent: Color
    let language: AppLanguage

    @State private var sourceURL: URL?
    @State private var sourceImage: CGImage?
    @State private var sourceDimensions: PhotoDimensions?
    @State private var sourceBytes: Int?

    @State private var aspect: PhotoAspectPreset = .original
    @State private var widthText: String = "1280"
    @State private var format: PhotoOutputFormat = .jpeg
    @State private var quality: Double = 0.85

    @State private var preview: CGImage?
    @State private var isWorking = false
    @State private var successMessage: String?
    @State private var errorMessage: String?

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    private static let widthPresets = [640, 1280, 1920, 2560]

    private var parsedWidth: Int? {
        let cleaned = widthText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(cleaned), value > 0 else { return nil }
        return value
    }

    private var outputDimensions: PhotoDimensions? {
        guard let width = parsedWidth, let cropped = croppedDimensions else { return nil }
        return try? PhotoTool.outputSize(croppedSize: cropped, targetWidth: width)
    }

    private var croppedDimensions: PhotoDimensions? {
        guard let sourceDimensions else { return nil }
        return PhotoTool.croppedSize(
            aspect: aspect,
            imageWidth: sourceDimensions.width,
            imageHeight: sourceDimensions.height
        )
    }

    private var isReadyToExport: Bool {
        sourceURL != nil && outputDimensions != nil && !isWorking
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

                if sourceImage != nil {
                    HStack(alignment: .top, spacing: 16) {
                        previewCard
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
            Text(tr("Фото", "Photo"))
                .font(.system(size: 28, weight: .bold))
                .tracking(-0.6)
            Text(tr(
                "Кадрирование и изменение размера. Оригинал не меняется, файлы никуда не отправляются.",
                "Crop and resize. The original stays untouched and files never leave your Mac."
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
                systemImage: sourceImage == nil ? "photo.on.rectangle.angled" : "photo.fill",
                tint: accent,
                size: 38,
                cornerRadius: 11
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(sourceURL?.lastPathComponent ?? tr("Фото не выбрано", "No photo selected"))
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                if let sourceDimensions, let sourceBytes {
                    Text("\(sourceDimensions.width) × \(sourceDimensions.height) · \(formattedBytes(sourceBytes))")
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                } else {
                    Text(tr("JPEG, PNG, HEIC, HEIF или TIFF до 40 МБ", "JPEG, PNG, HEIC, HEIF or TIFF up to 40 MB"))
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
                .disabled(isWorking)
            }
            Button(tr("Выбрать фото…", "Choose photo…")) {
                chooseSource()
            }
            .buttonStyle(PrimaryPillButtonStyle(tint: accent))
            .disabled(isWorking)
        }
        .glassCard(padding: 14, radius: 14)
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
                "tag.slash.fill",
                tr("Метаданные EXIF и геолокация из исходника не переносятся.", "EXIF and location metadata from the source are not carried over.")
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

    // MARK: - Preview

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text(tr("Предпросмотр", "Preview").uppercased())
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(0.9)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if let cropped = croppedDimensions {
                    Text("\(cropped.width) × \(cropped.height)")
                        .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black.opacity(0.28))
                if let preview {
                    Image(nsImage: NSImage(cgImage: preview, size: NSSize(width: preview.width, height: preview.height)))
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .padding(8)
                } else {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .frame(height: 260)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
            )
            Text(tr("Так будет выглядеть кадр с выбранной пропорцией.", "This is how the frame looks with the chosen aspect ratio."))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .glassCard(padding: 14, radius: 14)
    }

    // MARK: - Settings and export

    private var settingsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            labeled(tr("Пропорции", "Aspect ratio")) {
                PillSegmentedControl(
                    options: PhotoAspectPreset.allCases.map { preset in
                        PillSegment(value: preset, title: preset.displayTitle(for: language))
                    },
                    selection: $aspect,
                    tint: accent
                )
            }

            labeled(tr("Ширина результата, px", "Output width, px")) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        ForEach(Self.widthPresets, id: \.self) { preset in
                            let selected = parsedWidth == preset
                            Button {
                                widthText = "\(preset)"
                            } label: {
                                Text("\(preset)")
                                    .font(.system(size: 12, weight: selected ? .semibold : .medium).monospacedDigit())
                                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(
                                        selected ? Color.primary.opacity(0.13) : Color.primary.opacity(0.04),
                                        in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .strokeBorder(Color.primary.opacity(selected ? 0.14 : 0.06), lineWidth: 0.75)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    HStack(spacing: 8) {
                        TextField("1280", text: $widthText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                            .multilineTextAlignment(.trailing)
                            .frame(width: 64)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                Color.primary.opacity(0.055),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(
                                        outputDimensions == nil ? SpogTheme.danger.opacity(0.5) : Color.primary.opacity(0.09),
                                        lineWidth: 0.75
                                    )
                            )
                        Text(tr("от 16 до 12 000 px", "16 to 12,000 px"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    if outputDimensions == nil {
                        Text(tr(
                            "Введите целое число от 16 до 12 000, чтобы результат уложился в лимиты.",
                            "Enter a whole number from 16 to 12,000 so the result fits the limits."
                        ))
                        .font(.system(size: 11))
                        .foregroundStyle(SpogTheme.danger)
                    }
                }
            }

            labeled(tr("Формат", "Format")) {
                VStack(alignment: .leading, spacing: 9) {
                    PillSegmentedControl(
                        options: PhotoOutputFormat.allCases.map { item in
                            PillSegment(value: item, title: item.displayTitle(for: language))
                        },
                        selection: $format,
                        tint: accent
                    )
                    if format.isLossy {
                        HStack(spacing: 8) {
                            Slider(value: $quality, in: 0.3...1.0)
                                .controlSize(.small)
                            Text("\(Int((quality * 100).rounded()))%")
                                .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 38, alignment: .trailing)
                        }
                    } else {
                        Text(tr("PNG сохраняет прозрачность без потерь.", "PNG keeps transparency losslessly."))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let outputDimensions {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(accent)
                    Text(tr(
                        "Результат: \(outputDimensions.width) × \(outputDimensions.height) px, \(format.displayTitle(for: language))",
                        "Result: \(outputDimensions.width) × \(outputDimensions.height) px, \(format.displayTitle(for: language))"
                    ))
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    Spacer(minLength: 0)
                }
                .padding(9)
                .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button {
                    exportPhoto()
                } label: {
                    HStack(spacing: 6) {
                        if isWorking {
                            ProgressView()
                                .controlSize(.mini)
                        } else {
                            Image(systemName: "square.and.arrow.down")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        Text(isWorking ? tr("Сохраняю…", "Saving…") : tr("Сохранить копию…", "Save copy…"))
                    }
                }
                .buttonStyle(PrimaryPillButtonStyle(tint: accent))
                .disabled(!isReadyToExport)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .glassCard(padding: 16, radius: 14)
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
        panel.title = tr("Выбрать фото", "Choose a photo")
        panel.allowedContentTypes = PhotoTool.readableContentTypes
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
        do {
            let image = try PhotoTool.load(url: url)
            let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize
            sourceURL = url
            sourceImage = image
            sourceDimensions = PhotoDimensions(width: image.width, height: image.height)
            sourceBytes = bytes
            aspect = .original
            preview = PhotoTool.preview(image: image, aspect: .original, maxPixel: 900)
            let suggested = min(max(image.width, PhotoTool.minimumDimension), PhotoTool.maximumDimension)
            widthText = "\(suggested)"
        } catch {
            clearSource()
            errorMessage = errorDescription(error)
        }
    }

    private func clearSource() {
        sourceURL = nil
        sourceImage = nil
        sourceDimensions = nil
        sourceBytes = nil
        preview = nil
        successMessage = nil
        errorMessage = nil
    }

    private func refreshPreview() {
        guard let sourceImage else {
            preview = nil
            return
        }
        let currentAspect = aspect
        preview = PhotoTool.preview(image: sourceImage, aspect: currentAspect, maxPixel: 900)
    }

    private func exportPhoto() {
        guard let sourceURL, outputDimensions != nil, let width = parsedWidth else { return }
        errorMessage = nil
        successMessage = nil

        let options = PhotoExportOptions(
            aspect: aspect,
            width: width,
            format: format,
            quality: quality
        )
        let baseName = sourceURL.deletingPathExtension().lastPathComponent
        let panel = NSSavePanel()
        panel.title = tr("Сохранить копию", "Save a copy")
        panel.allowedContentTypes = [format.contentType]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "\(baseName)-\(width).\(format.fileExtension)"
        panel.begin { response in
            guard response == .OK, let destination = panel.url else { return }
            isWorking = true
            DispatchQueue.global(qos: .userInitiated).async {
                let outcome = Result { try PhotoTool.export(sourceURL: sourceURL, to: destination, options: options) }
                DispatchQueue.main.async {
                    isWorking = false
                    switch outcome {
                    case .success(let result):
                        successMessage = tr(
                            "Сохранено: \(destination.lastPathComponent) — \(result.dimensions.width) × \(result.dimensions.height) px, \(formattedBytes(result.byteCount)).",
                            "Saved: \(destination.lastPathComponent) — \(result.dimensions.width) × \(result.dimensions.height) px, \(formattedBytes(result.byteCount))."
                        )
                    case .failure(let error):
                        errorMessage = errorDescription(error)
                    }
                }
            }
        }
    }

    private func formattedBytes(_ bytes: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }

    private func errorDescription(_ error: Error) -> String {
        guard let toolError = error as? PhotoToolError else {
            return tr("Не удалось обработать фото.", "Could not process the photo.")
        }
        switch toolError {
        case .fileTooLarge:
            return tr("Файл больше 40 МБ — выберите изображение поменьше.", "The file is larger than 40 MB — choose a smaller image.")
        case .unsupportedType:
            return tr("Этот формат не поддерживается. Подойдут JPEG, PNG, HEIC, HEIF и TIFF.", "This format is not supported. Use JPEG, PNG, HEIC, HEIF or TIFF.")
        case .invalidImage:
            return tr("Не удалось прочитать изображение.", "The image could not be read.")
        case .tooManyPixels:
            return tr("Слишком большое изображение: более 64 Мп или сторона больше 24 000 px.", "The image is too large: over 64 MP or a side above 24,000 px.")
        case .invalidDimensions:
            return tr("Недопустимый размер результата.", "The result dimensions are not valid.")
        case .writeFailed:
            return tr("Не удалось сохранить файл. Проверьте папку и имя.", "Could not save the file. Check the folder and name.")
        }
    }
}
#endif
