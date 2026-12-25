import XCTest
import CoreGraphics
import ImageIO
import Foundation

@testable import SpogMacCore

final class PhotoToolsTests: XCTestCase {
    // MARK: - Helpers

    private func makeImage(
        width: Int,
        height: Int,
        draw: (CGContext) -> Void
    ) throws -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        let context = try XCTUnwrap(
            CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: space,
                bitmapInfo: info
            )
        )
        draw(context)
        return try XCTUnwrap(context.makeImage())
    }

    private func solidImage(width: Int, height: Int, red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat = 1) throws -> CGImage {
        try makeImage(width: width, height: height) { context in
            context.setFillColor(CGColor(red: red, green: green, blue: blue, alpha: alpha))
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    /// Returns RGBA bytes for the whole image (row-major, top-left origin after flip).
    private func pixels(of image: CGImage) throws -> [UInt8] {
        let width = image.width
        let height = image.height
        var data = [UInt8](repeating: 0, count: width * height * 4)
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        try data.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(
                CGContext(
                    data: buffer.baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width * 4,
                    space: space,
                    bitmapInfo: info
                )
            )
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return data
    }

    private func rgba(_ pixels: [UInt8], x: Int, y: Int, width: Int) -> (r: Int, g: Int, b: Int, a: Int) {
        let offset = (y * width + x) * 4
        return (
            Int(pixels[offset]),
            Int(pixels[offset + 1]),
            Int(pixels[offset + 2]),
            Int(pixels[offset + 3])
        )
    }

    private func decode(_ data: Data) throws -> CGImage {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        return try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("SpogPhotoToolsTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    // MARK: - Validation

    func testValidateRejectsEmptyOversizedAndInvalidMetadata() {
        XCTAssertNoThrow(try PhotoTool.validate(fileSize: 1_000, width: 1920, height: 1080))

        XCTAssertThrowsError(try PhotoTool.validate(fileSize: 0, width: 100, height: 100)) { error in
            XCTAssertEqual(error as? PhotoToolError, .fileTooLarge)
        }
        XCTAssertThrowsError(try PhotoTool.validate(fileSize: PhotoTool.maximumFileBytes + 1, width: 100, height: 100)) { error in
            XCTAssertEqual(error as? PhotoToolError, .fileTooLarge)
        }
        XCTAssertThrowsError(try PhotoTool.validate(fileSize: 100, width: 0, height: 100)) { error in
            XCTAssertEqual(error as? PhotoToolError, .invalidImage)
        }
        XCTAssertThrowsError(try PhotoTool.validate(fileSize: 100, width: 100, height: -1)) { error in
            XCTAssertEqual(error as? PhotoToolError, .invalidImage)
        }
        // 9000 × 9000 = 81M pixels > 64M limit.
        XCTAssertThrowsError(try PhotoTool.validate(fileSize: 100, width: 9000, height: 9000)) { error in
            XCTAssertEqual(error as? PhotoToolError, .tooManyPixels)
        }
        // Individual dimension above 2 × maximumDimension is rejected as too many pixels.
        XCTAssertThrowsError(try PhotoTool.validate(fileSize: 100, width: 30_000, height: 10)) { error in
            XCTAssertEqual(error as? PhotoToolError, .tooManyPixels)
        }
        // Boundary values pass (8000 × 8000 = exactly 64M pixels).
        XCTAssertNoThrow(try PhotoTool.validate(fileSize: PhotoTool.maximumFileBytes, width: 100, height: 100))
        XCTAssertNoThrow(try PhotoTool.validate(fileSize: 100, width: 8000, height: 8000))
    }

    // MARK: - Crop geometry

    func testCropRectForLandscapeImage() {
        let size = CGSize(width: 400, height: 200)
        XCTAssertEqual(PhotoTool.cropRect(aspect: .original, imageSize: size), CGRect(x: 0, y: 0, width: 400, height: 200))
        XCTAssertEqual(PhotoTool.cropRect(aspect: .square, imageSize: size), CGRect(x: 100, y: 0, width: 200, height: 200))
        // 4:3 → width = floor(200 * 4 / 3) = 266, x = floor((400 - 266) / 2) = 67.
        XCTAssertEqual(PhotoTool.cropRect(aspect: .fourThree, imageSize: size), CGRect(x: 67, y: 0, width: 266, height: 200))
        // 16:9 → width = floor(200 * 16 / 9) = 355, x = floor((400 - 355) / 2) = 22.
        XCTAssertEqual(PhotoTool.cropRect(aspect: .sixteenNine, imageSize: size), CGRect(x: 22, y: 0, width: 355, height: 200))
    }

    func testCropRectForPortraitImage() {
        let size = CGSize(width: 200, height: 400)
        // 16:9 in portrait → height = floor(200 / (16/9)) = 112, y = 144.
        XCTAssertEqual(PhotoTool.cropRect(aspect: .sixteenNine, imageSize: size), CGRect(x: 0, y: 144, width: 200, height: 112))
        XCTAssertEqual(PhotoTool.croppedSize(aspect: .sixteenNine, imageWidth: 200, imageHeight: 400), PhotoDimensions(width: 200, height: 112))
        XCTAssertEqual(PhotoTool.croppedSize(aspect: .original, imageWidth: 200, imageHeight: 400), PhotoDimensions(width: 200, height: 400))
    }

    func testOutputSizePreservesAspectAndValidatesTarget() throws {
        let sixteenNine = PhotoDimensions(width: 1600, height: 900)
        let half = try PhotoTool.outputSize(croppedSize: sixteenNine, targetWidth: 800)
        XCTAssertEqual(half, PhotoDimensions(width: 800, height: 450))

        let square = PhotoDimensions(width: 200, height: 200)
        let scaled = try PhotoTool.outputSize(croppedSize: square, targetWidth: 120)
        XCTAssertEqual(scaled, PhotoDimensions(width: 120, height: 120))

        let tall = PhotoDimensions(width: 100, height: 301)
        let tallOutput = try PhotoTool.outputSize(croppedSize: tall, targetWidth: 100)
        XCTAssertEqual(tallOutput, PhotoDimensions(width: 100, height: 301))

        XCTAssertThrowsError(try PhotoTool.outputSize(croppedSize: square, targetWidth: PhotoTool.minimumDimension - 1)) { error in
            XCTAssertEqual(error as? PhotoToolError, .invalidDimensions)
        }
        XCTAssertThrowsError(try PhotoTool.outputSize(croppedSize: square, targetWidth: PhotoTool.maximumDimension + 1)) { error in
            XCTAssertEqual(error as? PhotoToolError, .invalidDimensions)
        }
        XCTAssertThrowsError(try PhotoTool.outputSize(croppedSize: PhotoDimensions(width: 0, height: 10), targetWidth: 100)) { error in
            XCTAssertEqual(error as? PhotoToolError, .invalidDimensions)
        }
        // Extreme portrait ratio would exceed the pixel limit at this width.
        XCTAssertThrowsError(
            try PhotoTool.outputSize(croppedSize: PhotoDimensions(width: 16, height: 12_000), targetWidth: 12_000)
        ) { error in
            XCTAssertEqual(error as? PhotoToolError, .invalidDimensions)
        }
    }

    // MARK: - Rendering

    func testRenderCropsCenteredSquareAndResizes() throws {
        // 400×200: left half red, right half blue. A centred square crop keeps 100 px of each half.
        let image = try makeImage(width: 400, height: 200) { context in
            context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
            context.setFillColor(CGColor(red: 0, green: 0, blue: 1, alpha: 1))
            context.fill(CGRect(x: 200, y: 0, width: 200, height: 200))
        }
        let rendered = try PhotoTool.render(image: image, aspect: .square, targetWidth: 100)
        XCTAssertEqual(rendered.width, 100)
        XCTAssertEqual(rendered.height, 100)

        let data = try pixels(of: rendered)
        let left = rgba(data, x: 25, y: 50, width: 100)
        let right = rgba(data, x: 75, y: 50, width: 100)
        XCTAssertGreaterThan(left.r, 230)
        XCTAssertLessThan(left.b, 25)
        XCTAssertGreaterThan(right.b, 230)
        XCTAssertLessThan(right.r, 25)
    }

    func testRenderKeepsOriginalSizeWhenNoResizeIsNeeded() throws {
        let image = try solidImage(width: 120, height: 80, red: 0.2, green: 0.6, blue: 0.3)
        let rendered = try PhotoTool.render(image: image, aspect: .original, targetWidth: 120)
        XCTAssertEqual(rendered.width, 120)
        XCTAssertEqual(rendered.height, 80)
        // Crop-only path returns the cropped image directly.
        let square = try PhotoTool.render(image: image, aspect: .square, targetWidth: 80)
        XCTAssertEqual(square.width, 80)
        XCTAssertEqual(square.height, 80)
    }

    func testPreviewRespectsCropAndMaximumPixel() throws {
        let image = try solidImage(width: 400, height: 200, red: 0.4, green: 0.4, blue: 0.8)
        let original = try XCTUnwrap(PhotoTool.preview(image: image, aspect: .original, maxPixel: 100))
        XCTAssertEqual(original.width, 100)
        XCTAssertEqual(original.height, 50)

        let square = try XCTUnwrap(PhotoTool.preview(image: image, aspect: .square, maxPixel: 100))
        XCTAssertEqual(square.width, 100)
        XCTAssertEqual(square.height, 100)
    }

    // MARK: - Encoding

    func testEncodeJPEGAndPNGProducesDecodableImagesWithoutSourceMetadata() throws {
        // Opaque red image. JPEG is lossy, so allow a generous tolerance.
        let opaque = try solidImage(width: 64, height: 48, red: 0.9, green: 0.1, blue: 0.1)

        let jpeg = try PhotoTool.encode(opaque, format: .jpeg, quality: 0.9)
        XCTAssertEqual(Array(jpeg.prefix(2)), [0xFF, 0xD8])
        let decodedJPEG = try decode(jpeg)
        XCTAssertEqual(decodedJPEG.width, 64)
        XCTAssertEqual(decodedJPEG.height, 48)

        let png = try PhotoTool.encode(opaque, format: .png, quality: 0.5)
        XCTAssertEqual(Array(png.prefix(8)), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        let decodedPNG = try decode(png)
        XCTAssertEqual(decodedPNG.width, 64)
        XCTAssertEqual(decodedPNG.height, 48)

        // The encoder writes fresh containers: ImageIO may synthesize minimal
        // pixel-dimension EXIF fields, but no descriptive or location metadata.
        for data in [jpeg, png] {
            let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
            let properties = (CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]) ?? [:]
            XCTAssertNil(properties[kCGImagePropertyGPSDictionary])
            let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
            XCTAssertNil(exif[kCGImagePropertyExifUserComment])
            XCTAssertNil(exif[kCGImagePropertyExifDateTimeOriginal])
            let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
            XCTAssertNil(tiff[kCGImagePropertyTIFFArtist])
            XCTAssertNil(tiff[kCGImagePropertyTIFFMake])
        }
    }

    func testExportStripsSourceExifAndGPSMetadata() throws {
        let dir = try temporaryDirectory()
        let sourceURL = dir.appendingPathComponent("with-meta.jpg")
        let destinationURL = dir.appendingPathComponent("clean.jpg")

        let image = try solidImage(width: 80, height: 60, red: 0.2, green: 0.4, blue: 0.8)
        let output = NSMutableData()
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithData(output as CFMutableData, "public.jpeg" as CFString, 1, nil)
        )
        let metadata: [CFString: Any] = [
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifUserComment: "private note",
            ],
            kCGImagePropertyGPSDictionary: [
                kCGImagePropertyGPSLatitude: 55.75,
                kCGImagePropertyGPSLatitudeRef: "N",
            ],
            kCGImagePropertyTIFFDictionary: [
                kCGImagePropertyTIFFArtist: "Tester",
            ],
        ]
        CGImageDestinationAddImage(destination, image, metadata as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        try (output as Data).write(to: sourceURL)

        // Sanity check: the source actually carries metadata.
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(sourceURL as CFURL, nil))
        let sourceProperties = (CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]) ?? [:]
        XCTAssertNotNil(sourceProperties[kCGImagePropertyExifDictionary])
        XCTAssertNotNil(sourceProperties[kCGImagePropertyGPSDictionary])

        _ = try PhotoTool.export(
            sourceURL: sourceURL,
            to: destinationURL,
            options: PhotoExportOptions(aspect: .original, width: 80, format: .jpeg, quality: 0.9)
        )
        let resultData = try Data(contentsOf: destinationURL)
        let resultSource = try XCTUnwrap(CGImageSourceCreateWithData(resultData as CFData, nil))
        let resultProperties = (CGImageSourceCopyPropertiesAtIndex(resultSource, 0, nil) as? [CFString: Any]) ?? [:]
        XCTAssertNil(resultProperties[kCGImagePropertyGPSDictionary])
        let resultExif = resultProperties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        XCTAssertNil(resultExif[kCGImagePropertyExifUserComment])
        let tiff = resultProperties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
        XCTAssertNil(tiff[kCGImagePropertyTIFFArtist])
    }

    func testEncodeJPEGFlattensTransparencyOntoWhiteAndPNGKeepsAlpha() throws {
        let clearRed = try solidImage(width: 32, height: 32, red: 1, green: 0, blue: 0, alpha: 0)

        let jpeg = try PhotoTool.encode(clearRed, format: .jpeg, quality: 1.0)
        let jpegPixels = try pixels(of: try decode(jpeg))
        let center = rgba(jpegPixels, x: 16, y: 16, width: 32)
        XCTAssertGreaterThan(center.r, 235)
        XCTAssertGreaterThan(center.g, 235)
        XCTAssertGreaterThan(center.b, 235)

        let png = try PhotoTool.encode(clearRed, format: .png, quality: 1.0)
        let pngPixels = try pixels(of: try decode(png))
        let pngCenter = rgba(pngPixels, x: 16, y: 16, width: 32)
        XCTAssertEqual(pngCenter.a, 0)
    }

    func testEncodeClampsQuality() throws {
        let image = try solidImage(width: 16, height: 16, red: 0.2, green: 0.7, blue: 0.4)
        let low = try PhotoTool.encode(image, format: .jpeg, quality: -5)
        let high = try PhotoTool.encode(image, format: .jpeg, quality: 42)
        XCTAssertGreaterThan(high.count, 0)
        XCTAssertGreaterThan(low.count, 0)
        XCTAssertGreaterThan(high.count, low.count)
    }

    // MARK: - File workflow

    func testInspectAndExportFromFile() throws {
        let dir = try temporaryDirectory()
        let sourceURL = dir.appendingPathComponent("source.png")
        let image = try makeImage(width: 300, height: 200) { context in
            context.setFillColor(CGColor(red: 0.1, green: 0.5, blue: 0.9, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 300, height: 200))
        }
        let sourceData = try PhotoTool.encode(image, format: .png, quality: 1)
        try sourceData.write(to: sourceURL)

        let inspected = try PhotoTool.inspect(url: sourceURL)
        XCTAssertEqual(inspected, PhotoDimensions(width: 300, height: 200))
        let loaded = try PhotoTool.load(url: sourceURL)
        XCTAssertEqual(loaded.width, 300)
        XCTAssertEqual(loaded.height, 200)

        let destinationURL = dir.appendingPathComponent("out.jpg")
        let result = try PhotoTool.export(
            sourceURL: sourceURL,
            to: destinationURL,
            options: PhotoExportOptions(aspect: .square, width: 120, format: .jpeg, quality: 0.8)
        )
        XCTAssertEqual(result.dimensions, PhotoDimensions(width: 120, height: 120))
        let written = try Data(contentsOf: destinationURL)
        XCTAssertEqual(written.count, result.byteCount)
        XCTAssertEqual(try PhotoTool.inspect(url: destinationURL), PhotoDimensions(width: 120, height: 120))
        // Original is untouched.
        XCTAssertEqual(try Data(contentsOf: sourceURL), sourceData)
    }

    func testExportRefusesToOverwriteSource() throws {
        let dir = try temporaryDirectory()
        let sourceURL = dir.appendingPathComponent("source.png")
        let image = try solidImage(width: 64, height: 64, red: 0.3, green: 0.3, blue: 0.3)
        let data = try PhotoTool.encode(image, format: .png, quality: 1)
        try data.write(to: sourceURL)

        XCTAssertThrowsError(
            try PhotoTool.export(
                sourceURL: sourceURL,
                to: sourceURL,
                options: PhotoExportOptions(aspect: .square, width: 32)
            )
        ) { error in
            XCTAssertEqual(error as? PhotoToolError, .writeFailed)
        }
        // Also via a differently spelled path.
        let aliasURL = dir.appendingPathComponent("./source.png")
        XCTAssertThrowsError(
            try PhotoTool.export(
                sourceURL: sourceURL,
                to: aliasURL,
                options: PhotoExportOptions(aspect: .square, width: 32)
            )
        ) { error in
            XCTAssertEqual(error as? PhotoToolError, .writeFailed)
        }
        XCTAssertEqual(try Data(contentsOf: sourceURL), data)
    }

    func testExportRejectsUnsupportedTypeAndOversizedFile() throws {
        let dir = try temporaryDirectory()
        let textURL = dir.appendingPathComponent("note.txt")
        try Data("hello".utf8).write(to: textURL)
        let outURL = dir.appendingPathComponent("out.png")

        XCTAssertThrowsError(
            try PhotoTool.export(sourceURL: textURL, to: outURL, options: PhotoExportOptions(width: 64))
        ) { error in
            XCTAssertEqual(error as? PhotoToolError, .unsupportedType)
        }

        let image = try solidImage(width: 16, height: 16, red: 0.5, green: 0.5, blue: 0.5)
        var bigData = try PhotoTool.encode(image, format: .png, quality: 1)
        // Pad a valid PNG past the size limit; the type sniff still sees PNG.
        bigData.append(Data(count: PhotoTool.maximumFileBytes))
        let bigURL = dir.appendingPathComponent("big.png")
        try bigData.write(to: bigURL)
        XCTAssertThrowsError(
            try PhotoTool.export(sourceURL: bigURL, to: outURL, options: PhotoExportOptions(width: 64))
        ) { error in
            XCTAssertEqual(error as? PhotoToolError, .fileTooLarge)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: outURL.path))
    }

    func testExportReportsWriteFailureForMissingDirectory() throws {
        let dir = try temporaryDirectory()
        let sourceURL = dir.appendingPathComponent("source.png")
        let image = try solidImage(width: 32, height: 32, red: 0.6, green: 0.2, blue: 0.2)
        try PhotoTool.encode(image, format: .png, quality: 1).write(to: sourceURL)

        let missingDirectoryURL = dir.appendingPathComponent("missing/out.png")
        XCTAssertThrowsError(
            try PhotoTool.export(sourceURL: sourceURL, to: missingDirectoryURL, options: PhotoExportOptions(width: 16))
        ) { error in
            XCTAssertEqual(error as? PhotoToolError, .writeFailed)
        }
    }

    func testFormatMetadata() {
        XCTAssertEqual(PhotoOutputFormat.jpeg.fileExtension, "jpg")
        XCTAssertEqual(PhotoOutputFormat.png.fileExtension, "png")
        XCTAssertTrue(PhotoOutputFormat.jpeg.isLossy)
        XCTAssertFalse(PhotoOutputFormat.png.isLossy)
        XCTAssertTrue(PhotoOutputFormat.png.supportsTransparency)
        XCTAssertEqual(PhotoOutputFormat.allCases.map { $0.displayTitle(for: .en) }, ["JPEG", "PNG"])
        XCTAssertEqual(PhotoAspectPreset.allCases.map { $0.displayTitle(for: .ru) }, ["Оригинал", "1:1", "4:3", "16:9"])
        XCTAssertNil(PhotoAspectPreset.original.ratio)
        XCTAssertEqual(PhotoAspectPreset.sixteenNine.ratio ?? 0, 16.0 / 9.0, accuracy: 0.0001)
    }
}
