import Foundation
import AVFoundation
import CoreGraphics
import UniformTypeIdentifiers

/// Output presets for the bounded local video trimmer.
public enum VideoTrimPreset: String, Codable, CaseIterable, Identifiable {
    case highestQuality
    case mediumQuality
    case passthrough

    public var id: String { rawValue }

    public var assetPresetName: String {
        switch self {
        case .highestQuality: return AVAssetExportPresetHighestQuality
        case .mediumQuality: return AVAssetExportPresetMediumQuality
        case .passthrough: return AVAssetExportPresetPassthrough
        }
    }

    public var fileType: AVFileType {
        self == .passthrough ? .mov : .mp4
    }

    public var fileExtension: String {
        self == .passthrough ? "mov" : "mp4"
    }

    /// Passthrough copies existing tracks without re-encoding; quick, but cut
    /// points are limited to what the source container allows.
    public var isLossless: Bool {
        self == .passthrough
    }

    public var contentType: UTType {
        self == .passthrough ? .quickTimeMovie : .mpeg4Movie
    }

    public func displayTitle(for language: AppLanguage) -> String {
        switch self {
        case .highestQuality:
            return language == .ru ? "Высокое" : "High"
        case .mediumQuality:
            return language == .ru ? "Компактное" : "Compact"
        case .passthrough:
            return language == .ru ? "Без кодирования" : "Passthrough"
        }
    }

    public func detailTitle(for language: AppLanguage) -> String {
        switch self {
        case .highestQuality:
            return language == .ru ? "MP4 · лучшее качество, дольше" : "MP4 · best quality, slower"
        case .mediumQuality:
            return language == .ru ? "MP4 · меньше размер" : "MP4 · smaller file"
        case .passthrough:
            return language == .ru ? "MOV · быстро, без перекодирования" : "MOV · fast, no re-encode"
        }
    }
}

public struct VideoDimensions: Equatable {
    public let width: Int
    public let height: Int

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }

    public var pixelCount: Int64 {
        Int64(width) * Int64(height)
    }
}

public struct VideoInfo: Equatable {
    public let duration: TimeInterval
    public let dimensions: VideoDimensions?
    public let hasAudio: Bool

    public init(duration: TimeInterval, dimensions: VideoDimensions?, hasAudio: Bool) {
        self.duration = duration
        self.dimensions = dimensions
        self.hasAudio = hasAudio
    }
}

/// Trim range in seconds from the start of the source video.
public struct VideoTrim: Equatable {
    public let start: TimeInterval
    public let end: TimeInterval

    public init(start: TimeInterval, end: TimeInterval) {
        self.start = start
        self.end = end
    }

    public var duration: TimeInterval {
        end - start
    }
}

public struct VideoExportOptions: Equatable {
    public var trim: VideoTrim
    public var preset: VideoTrimPreset

    public init(trim: VideoTrim, preset: VideoTrimPreset = .highestQuality) {
        self.trim = trim
        self.preset = preset
    }
}

public struct VideoExportResult: Equatable {
    public let duration: TimeInterval
    public let byteCount: Int

    public init(duration: TimeInterval, byteCount: Int) {
        self.duration = duration
        self.byteCount = byteCount
    }
}

public enum VideoToolError: Error, Equatable {
    case fileTooLarge
    case unsupportedType
    case invalidVideo
    case tooLong
    case invalidRange
    case invalidOutput
    case exportFailed
    case writeFailed
}

/// Local-only video trimming built on system AVFoundation.
/// No network access, no hidden recording, and the source file is never modified.
public enum VideoTool {
    public static let maximumFileBytes = 2 * 1024 * 1024 * 1024
    public static let maximumDuration: TimeInterval = 4 * 60 * 60
    public static let minimumClipDuration: TimeInterval = 0.5
    public static let supportedFileExtensions: [String] = ["mp4", "mov", "m4v"]

    public static let readableContentTypes: [UTType] = {
        var types: [UTType] = [.mpeg4Movie, .quickTimeMovie]
        if let m4v = UTType(filenameExtension: "m4v"), !types.contains(m4v) {
            types.append(m4v)
        }
        return types
    }()

    public static func isSupportedFile(_ url: URL) -> Bool {
        supportedFileExtensions.contains(url.pathExtension.lowercased())
    }

    /// Validates already-known metadata without touching the video decoder.
    public static func validate(fileSize: Int, duration: TimeInterval, hasVideoTrack: Bool) throws {
        guard fileSize > 0 else { throw VideoToolError.invalidVideo }
        guard fileSize <= maximumFileBytes else { throw VideoToolError.fileTooLarge }
        guard duration.isFinite, duration > 0, hasVideoTrack else { throw VideoToolError.invalidVideo }
        guard duration <= maximumDuration else { throw VideoToolError.tooLong }
    }

    /// Clamps the end to the asset duration and enforces a positive minimum clip length.
    public static func validateTrim(start: TimeInterval, end: TimeInterval, assetDuration: TimeInterval) throws -> VideoTrim {
        guard assetDuration.isFinite, assetDuration > 0 else { throw VideoToolError.invalidVideo }
        guard start.isFinite, end.isFinite, start >= 0 else { throw VideoToolError.invalidRange }
        let clampedEnd = min(end, assetDuration)
        guard clampedEnd > start else { throw VideoToolError.invalidRange }
        let clip = clampedEnd - start
        guard clip.isFinite, clip >= minimumClipDuration else { throw VideoToolError.invalidRange }
        return VideoTrim(start: start, end: clampedEnd)
    }

    /// CMTimeRange used by the exporter; 600 is the conventional video timescale.
    public static func timeRange(for trim: VideoTrim) -> CMTimeRange {
        let start = CMTime(seconds: trim.start, preferredTimescale: 600)
        let duration = CMTime(seconds: trim.duration, preferredTimescale: 600)
        return CMTimeRange(start: start, duration: duration)
    }

    public static func inspect(url: URL) async throws -> VideoInfo {
        guard url.isFileURL else { throw VideoToolError.unsupportedType }
        guard isSupportedFile(url) else { throw VideoToolError.unsupportedType }
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        guard let fileSize = values?.fileSize, fileSize > 0 else { throw VideoToolError.invalidVideo }
        guard fileSize <= maximumFileBytes else { throw VideoToolError.fileTooLarge }

        let asset = AVURLAsset(url: url)
        let duration: CMTime
        let videoTracks: [AVAssetTrack]
        let audioTracks: [AVAssetTrack]
        do {
            duration = try await asset.load(.duration)
            videoTracks = try await asset.loadTracks(withMediaType: .video)
            audioTracks = try await asset.loadTracks(withMediaType: .audio)
        } catch {
            throw VideoToolError.invalidVideo
        }
        let seconds = duration.seconds
        try validate(fileSize: fileSize, duration: seconds, hasVideoTrack: !videoTracks.isEmpty)

        var dimensions: VideoDimensions?
        if let track = videoTracks.first,
           let (naturalSize, transform) = try? await track.load(.naturalSize, .preferredTransform) {
            let displaySize = naturalSize.applying(transform)
            let width = Int(abs(displaySize.width).rounded())
            let height = Int(abs(displaySize.height).rounded())
            if width > 0, height > 0 {
                dimensions = VideoDimensions(width: width, height: height)
            }
        }
        return VideoInfo(duration: seconds, dimensions: dimensions, hasAudio: !audioTracks.isEmpty)
    }

    /// Trims `sourceURL` into a new file at `destinationURL`.
    /// The source is never modified; an existing destination chosen by the user is replaced.
    public static func export(
        sourceURL: URL,
        to destinationURL: URL,
        options: VideoExportOptions
    ) async throws -> VideoExportResult {
        guard sourceURL.isFileURL, destinationURL.isFileURL else {
            throw VideoToolError.unsupportedType
        }
        if sourceURL.standardizedFileURL == destinationURL.standardizedFileURL {
            throw VideoToolError.writeFailed
        }
        guard destinationURL.pathExtension.lowercased() == options.preset.fileExtension else {
            throw VideoToolError.invalidOutput
        }
        let info = try await inspect(url: sourceURL)
        let trim = try validateTrim(
            start: options.trim.start,
            end: options.trim.end,
            assetDuration: info.duration
        )

        let asset = AVURLAsset(url: sourceURL)
        guard let session = AVAssetExportSession(asset: asset, presetName: options.preset.assetPresetName),
              session.supportedFileTypes.contains(options.preset.fileType)
        else {
            throw VideoToolError.exportFailed
        }

        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try? FileManager.default.removeItem(at: destinationURL)
        }
        session.timeRange = timeRange(for: trim)
        session.shouldOptimizeForNetworkUse = false
        // Do not carry source metadata (title, creation date, location) into
        // the exported copy; the original file keeps everything untouched.
        session.metadata = []
        session.metadataItemFilter = AVMetadataItemFilter.forSharing()

        if #available(macOS 15.0, *) {
            do {
                try await session.export(to: destinationURL, as: options.preset.fileType)
            } catch {
                try? FileManager.default.removeItem(at: destinationURL)
                throw VideoToolError.exportFailed
            }
        } else {
            session.outputURL = destinationURL
            session.outputFileType = options.preset.fileType
            await withCheckedContinuation { continuation in
                session.exportAsynchronously {
                    continuation.resume()
                }
            }
            guard session.status == .completed else {
                try? FileManager.default.removeItem(at: destinationURL)
                throw VideoToolError.exportFailed
            }
        }

        let outputValues = try? destinationURL.resourceValues(forKeys: [.fileSizeKey])
        guard let byteCount = outputValues?.fileSize, byteCount > 0 else {
            try? FileManager.default.removeItem(at: destinationURL)
            throw VideoToolError.writeFailed
        }
        return VideoExportResult(duration: trim.duration, byteCount: byteCount)
    }
}
