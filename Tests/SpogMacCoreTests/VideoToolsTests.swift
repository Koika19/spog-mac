import XCTest
import AVFoundation
import CoreMedia
import CoreVideo
import CoreGraphics
import Foundation

@testable import SpogMacCore

final class VideoToolsTests: XCTestCase {
    private struct FixtureError: Error {}

    // MARK: - Helpers

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("SpogVideoToolsTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func makePixelBuffer(width: Int, height: Int, red: CGFloat, green: CGFloat, blue: CGFloat) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        let attributes: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &buffer
        )
        guard status == kCVReturnSuccess, let pixelBuffer = buffer else { return nil }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(pixelBuffer),
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else {
            return nil
        }
        context.setFillColor(CGColor(red: red, green: green, blue: blue, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return pixelBuffer
    }

    /// Writes a short H.264 MP4 with solid-colour frames using system AVFoundation.
    private func makeTestVideo(
        at url: URL,
        duration: TimeInterval = 2.0,
        width: Int = 320,
        height: Int = 240,
        fps: Int32 = 30,
        fileType: AVFileType = .mp4
    ) async throws {
        try? FileManager.default.removeItem(at: url)
        let writer = try XCTUnwrap(AVAssetWriter(outputURL: url, fileType: fileType))
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ]
        let titleItem = AVMutableMetadataItem()
        titleItem.identifier = .commonIdentifierTitle
        titleItem.value = "Private title" as NSString
        let locationItem = AVMutableMetadataItem()
        locationItem.identifier = .quickTimeMetadataLocationISO6709
        locationItem.value = "+55.7558+037.6173/" as NSString
        writer.metadata = [titleItem, locationItem]

        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height,
            ]
        )
        guard writer.canAdd(input) else { throw FixtureError() }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? FixtureError() }
        writer.startSession(atSourceTime: .zero)

        let frameCount = max(1, Int((duration * Double(fps)).rounded()))
        for index in 0..<frameCount {
            var waited = 0
            while !input.isReadyForMoreMediaData && waited < 2000 {
                try await Task.sleep(nanoseconds: 5_000_000)
                waited += 1
            }
            guard input.isReadyForMoreMediaData else { throw FixtureError() }
            let phase = CGFloat(index) / CGFloat(max(frameCount, 1))
            let buffer = try XCTUnwrap(makePixelBuffer(width: width, height: height, red: 0.2 + 0.6 * phase, green: 0.3, blue: 0.7))
            let time = CMTime(value: CMTimeValue(index), timescale: fps)
            guard adaptor.append(buffer, withPresentationTime: time) else {
                throw writer.error ?? FixtureError()
            }
        }
        input.markAsFinished()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            writer.finishWriting { continuation.resume() }
        }
        if writer.status != .completed {
            throw writer.error ?? FixtureError()
        }
    }

    // MARK: - Pure validation

    func testValidateMetadataLimits() {
        XCTAssertNoThrow(try VideoTool.validate(fileSize: 1_000, duration: 10, hasVideoTrack: true))

        XCTAssertThrowsError(try VideoTool.validate(fileSize: 0, duration: 10, hasVideoTrack: true)) { error in
            XCTAssertEqual(error as? VideoToolError, .invalidVideo)
        }
        XCTAssertThrowsError(try VideoTool.validate(fileSize: 1_000, duration: 0, hasVideoTrack: true)) { error in
            XCTAssertEqual(error as? VideoToolError, .invalidVideo)
        }
        XCTAssertThrowsError(try VideoTool.validate(fileSize: 1_000, duration: .nan, hasVideoTrack: true)) { error in
            XCTAssertEqual(error as? VideoToolError, .invalidVideo)
        }
        XCTAssertThrowsError(try VideoTool.validate(fileSize: 1_000, duration: 10, hasVideoTrack: false)) { error in
            XCTAssertEqual(error as? VideoToolError, .invalidVideo)
        }
        XCTAssertThrowsError(try VideoTool.validate(fileSize: VideoTool.maximumFileBytes + 1, duration: 10, hasVideoTrack: true)) { error in
            XCTAssertEqual(error as? VideoToolError, .fileTooLarge)
        }
        XCTAssertThrowsError(try VideoTool.validate(fileSize: 1_000, duration: VideoTool.maximumDuration + 1, hasVideoTrack: true)) { error in
            XCTAssertEqual(error as? VideoToolError, .tooLong)
        }
        XCTAssertNoThrow(try VideoTool.validate(fileSize: VideoTool.maximumFileBytes, duration: VideoTool.maximumDuration, hasVideoTrack: true))
    }

    func testValidateTrimClampsEndAndEnforcesMinimumClip() throws {
        let full = try VideoTool.validateTrim(start: 0, end: 10, assetDuration: 10)
        XCTAssertEqual(full, VideoTrim(start: 0, end: 10))

        // End beyond the asset is clamped to the asset duration.
        let clamped = try VideoTool.validateTrim(start: 2, end: 99, assetDuration: 10)
        XCTAssertEqual(clamped, VideoTrim(start: 2, end: 10))
        XCTAssertEqual(clamped.duration, 8, accuracy: 0.0001)

        let exactlyMinimum = try VideoTool.validateTrim(
            start: 0,
            end: VideoTool.minimumClipDuration,
            assetDuration: 10
        )
        XCTAssertEqual(exactlyMinimum.duration, VideoTool.minimumClipDuration, accuracy: 0.0001)

        XCTAssertThrowsError(try VideoTool.validateTrim(start: -1, end: 5, assetDuration: 10)) { error in
            XCTAssertEqual(error as? VideoToolError, .invalidRange)
        }
        XCTAssertThrowsError(try VideoTool.validateTrim(start: 5, end: 5, assetDuration: 10)) { error in
            XCTAssertEqual(error as? VideoToolError, .invalidRange)
        }
        XCTAssertThrowsError(try VideoTool.validateTrim(start: 5, end: 4, assetDuration: 10)) { error in
            XCTAssertEqual(error as? VideoToolError, .invalidRange)
        }
        XCTAssertThrowsError(try VideoTool.validateTrim(start: 9.8, end: 10, assetDuration: 10)) { error in
            XCTAssertEqual(error as? VideoToolError, .invalidRange)
        }
        XCTAssertThrowsError(try VideoTool.validateTrim(start: 12, end: 14, assetDuration: 10)) { error in
            XCTAssertEqual(error as? VideoToolError, .invalidRange)
        }
        XCTAssertThrowsError(try VideoTool.validateTrim(start: 0, end: .infinity, assetDuration: 10)) { error in
            XCTAssertEqual(error as? VideoToolError, .invalidRange)
        }
        XCTAssertThrowsError(try VideoTool.validateTrim(start: 0, end: 5, assetDuration: 0)) { error in
            XCTAssertEqual(error as? VideoToolError, .invalidVideo)
        }
    }

    func testTimeRangeUsesVideoTimescale() {
        let range = VideoTool.timeRange(for: VideoTrim(start: 1.5, end: 4.0))
        XCTAssertEqual(range.start.seconds, 1.5, accuracy: 0.002)
        XCTAssertEqual(range.duration.seconds, 2.5, accuracy: 0.002)
        XCTAssertEqual(range.start.timescale, 600)
        XCTAssertEqual(range.duration.timescale, 600)
    }

    func testPresetMetadataAndSupportedFiles() {
        XCTAssertEqual(VideoTrimPreset.highestQuality.fileExtension, "mp4")
        XCTAssertEqual(VideoTrimPreset.mediumQuality.fileExtension, "mp4")
        XCTAssertEqual(VideoTrimPreset.passthrough.fileExtension, "mov")
        XCTAssertEqual(VideoTrimPreset.highestQuality.fileType, .mp4)
        XCTAssertEqual(VideoTrimPreset.passthrough.fileType, .mov)
        XCTAssertTrue(VideoTrimPreset.passthrough.isLossless)
        XCTAssertFalse(VideoTrimPreset.highestQuality.isLossless)
        XCTAssertEqual(VideoTrimPreset.allCases.count, 3)

        XCTAssertTrue(VideoTool.isSupportedFile(URL(fileURLWithPath: "/tmp/a.MP4")))
        XCTAssertTrue(VideoTool.isSupportedFile(URL(fileURLWithPath: "/tmp/a.mov")))
        XCTAssertTrue(VideoTool.isSupportedFile(URL(fileURLWithPath: "/tmp/a.m4v")))
        XCTAssertFalse(VideoTool.isSupportedFile(URL(fileURLWithPath: "/tmp/a.txt")))
        XCTAssertFalse(VideoTool.isSupportedFile(URL(fileURLWithPath: "/tmp/a.png")))
        XCTAssertFalse(VideoTool.isSupportedFile(URL(fileURLWithPath: "/tmp/noext")))

        let identifiers = Set(VideoTool.readableContentTypes.map(\.identifier))
        XCTAssertTrue(identifiers.contains("public.mpeg-4"))
        XCTAssertTrue(identifiers.contains("com.apple.quicktime-movie"))
    }

    // MARK: - Generated video

    func testInspectGeneratedVideo() async throws {
        let dir = try temporaryDirectory()
        let url = dir.appendingPathComponent("sample.mp4")
        try await makeTestVideo(at: url)

        let info = try await VideoTool.inspect(url: url)
        XCTAssertEqual(info.duration, 2.0, accuracy: 0.25)
        XCTAssertEqual(info.dimensions, VideoDimensions(width: 320, height: 240))
        XCTAssertFalse(info.hasAudio)
    }

    func testExportTrimmedVideoKeepsSourceUntouched() async throws {
        let dir = try temporaryDirectory()
        let sourceURL = dir.appendingPathComponent("source.mp4")
        try await makeTestVideo(at: sourceURL)
        let originalData = try Data(contentsOf: sourceURL)

        let outputURL = dir.appendingPathComponent("trimmed.mp4")
        let options = VideoExportOptions(
            trim: VideoTrim(start: 0.4, end: 1.4),
            preset: .highestQuality
        )
        let result = try await VideoTool.export(sourceURL: sourceURL, to: outputURL, options: options)
        XCTAssertEqual(result.duration, 1.0, accuracy: 0.001)
        XCTAssertGreaterThan(result.byteCount, 0)

        let written = try Data(contentsOf: outputURL)
        XCTAssertEqual(written.count, result.byteCount)
        let outputInfo = try await VideoTool.inspect(url: outputURL)
        XCTAssertEqual(outputInfo.duration, 1.0, accuracy: 0.25)
        XCTAssertEqual(outputInfo.dimensions, VideoDimensions(width: 320, height: 240))
        XCTAssertFalse(outputInfo.hasAudio)

        // Original is untouched and keeps its metadata.
        XCTAssertEqual(try Data(contentsOf: sourceURL), originalData)
        let sourceAsset = AVURLAsset(url: sourceURL)
        let sourceMetadata = try await sourceAsset.load(.metadata)
        XCTAssertTrue(sourceMetadata.contains { ($0.value as? String) == "Private title" })
        XCTAssertTrue(sourceMetadata.contains { (($0.value as? String) ?? "").contains("+55.7558") })

        // Exported copy carries no source metadata.
        let outputAsset = AVURLAsset(url: outputURL)
        let outputMetadata = try await outputAsset.load(.metadata)
        XCTAssertFalse(outputMetadata.contains { ($0.value as? String) == "Private title" })
        XCTAssertFalse(outputMetadata.contains { (($0.value as? String) ?? "").contains("+55.7558") })
        XCTAssertTrue(outputMetadata.isEmpty, "Expected no metadata, got \(outputMetadata.map { $0.identifier?.rawValue ?? "nil" })")
    }

    func testExportReplacesExistingDestinationChosenByUser() async throws {
        let dir = try temporaryDirectory()
        let sourceURL = dir.appendingPathComponent("source.mp4")
        try await makeTestVideo(at: sourceURL, duration: 1.5)

        let outputURL = dir.appendingPathComponent("existing.mp4")
        try Data("old content".utf8).write(to: outputURL)

        let result = try await VideoTool.export(
            sourceURL: sourceURL,
            to: outputURL,
            options: VideoExportOptions(trim: VideoTrim(start: 0, end: 1.0), preset: .mediumQuality)
        )
        XCTAssertGreaterThan(result.byteCount, 0)
        let written = try Data(contentsOf: outputURL)
        XCTAssertGreaterThan(written.count, 12)
        let info = try await VideoTool.inspect(url: outputURL)
        XCTAssertEqual(info.duration, 1.0, accuracy: 0.25)
    }

    func testExportPassthroughToMov() async throws {
        let dir = try temporaryDirectory()
        let sourceURL = dir.appendingPathComponent("source.mp4")
        try await makeTestVideo(at: sourceURL, duration: 2.0)

        let outputURL = dir.appendingPathComponent("trimmed.mov")
        let result = try await VideoTool.export(
            sourceURL: sourceURL,
            to: outputURL,
            options: VideoExportOptions(trim: VideoTrim(start: 0.2, end: 1.6), preset: .passthrough)
        )
        XCTAssertEqual(result.duration, 1.4, accuracy: 0.001)
        let info = try await VideoTool.inspect(url: outputURL)
        XCTAssertGreaterThanOrEqual(info.duration, 1.0)
        XCTAssertLessThanOrEqual(info.duration, 1.8)

        let outputMetadata = try await AVURLAsset(url: outputURL).load(.metadata)
        XCTAssertTrue(outputMetadata.isEmpty)
    }

    func testExportRefusesSameFileWrongExtensionAndBadInputs() async throws {
        let dir = try temporaryDirectory()
        let sourceURL = dir.appendingPathComponent("source.mp4")
        try await makeTestVideo(at: sourceURL, duration: 1.5)
        let originalData = try Data(contentsOf: sourceURL)

        // Same file.
        do {
            _ = try await VideoTool.export(
                sourceURL: sourceURL,
                to: sourceURL,
                options: VideoExportOptions(trim: VideoTrim(start: 0, end: 1.0))
            )
            XCTFail("Expected writeFailed")
        } catch {
            XCTAssertEqual(error as? VideoToolError, .writeFailed)
        }

        // Extension does not match preset.
        do {
            _ = try await VideoTool.export(
                sourceURL: sourceURL,
                to: dir.appendingPathComponent("wrong.mov"),
                options: VideoExportOptions(trim: VideoTrim(start: 0, end: 1.0), preset: .highestQuality)
            )
            XCTFail("Expected invalidOutput")
        } catch {
            XCTAssertEqual(error as? VideoToolError, .invalidOutput)
        }

        // Out-of-range trim.
        do {
            _ = try await VideoTool.export(
                sourceURL: sourceURL,
                to: dir.appendingPathComponent("range.mp4"),
                options: VideoExportOptions(trim: VideoTrim(start: 4, end: 5), preset: .highestQuality)
            )
            XCTFail("Expected invalidRange")
        } catch {
            XCTAssertEqual(error as? VideoToolError, .invalidRange)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appendingPathComponent("range.mp4").path))

        // Unsupported extension.
        let textURL = dir.appendingPathComponent("note.txt")
        try Data("hello".utf8).write(to: textURL)
        do {
            _ = try await VideoTool.inspect(url: textURL)
            XCTFail("Expected unsupportedType")
        } catch {
            XCTAssertEqual(error as? VideoToolError, .unsupportedType)
        }
        do {
            _ = try await VideoTool.export(
                sourceURL: textURL,
                to: dir.appendingPathComponent("out.mp4"),
                options: VideoExportOptions(trim: VideoTrim(start: 0, end: 1.0))
            )
            XCTFail("Expected unsupportedType")
        } catch {
            XCTAssertEqual(error as? VideoToolError, .unsupportedType)
        }

        // Fake MP4 content (extension only).
        let fakeURL = dir.appendingPathComponent("fake.mp4")
        try Data("not a video".utf8).write(to: fakeURL)
        do {
            _ = try await VideoTool.inspect(url: fakeURL)
            XCTFail("Expected invalidVideo")
        } catch {
            XCTAssertEqual(error as? VideoToolError, .invalidVideo)
        }

        // Non-file URL.
        do {
            _ = try await VideoTool.inspect(url: URL(string: "https://example.com/a.mp4")!)
            XCTFail("Expected unsupportedType")
        } catch {
            XCTAssertEqual(error as? VideoToolError, .unsupportedType)
        }

        XCTAssertEqual(try Data(contentsOf: sourceURL), originalData)
    }
}
