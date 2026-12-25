import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Output formats supported by the bounded photo tool.
public enum PhotoOutputFormat: String, Codable, CaseIterable, Identifiable {
    case jpeg
    case png

    public var id: String { rawValue }

    public func displayTitle(for language: AppLanguage) -> String {
        switch self {
        case .jpeg: return "JPEG"
        case .png: return "PNG"
        }
    }

    public var fileExtension: String {
        switch self {
        case .jpeg: return "jpg"
        case .png: return "png"
        }
    }

    public var contentType: UTType {
        switch self {
        case .jpeg: return .jpeg
        case .png: return .png
        }
    }

    public var isLossy: Bool {
        self == .jpeg
    }

    public var supportsTransparency: Bool {
        self == .png
    }
}

/// Centred crop presets. The original aspect ratio keeps the full frame.
public enum PhotoAspectPreset: String, Codable, CaseIterable, Identifiable {
    case original
    case square
    case fourThree
    case sixteenNine

    public var id: String { rawValue }

    public var ratio: CGFloat? {
        switch self {
        case .original: return nil
        case .square: return 1
        case .fourThree: return 4.0 / 3.0
        case .sixteenNine: return 16.0 / 9.0
        }
    }

    public func displayTitle(for language: AppLanguage) -> String {
        switch self {
        case .original:
            return language == .ru ? "Оригинал" : "Original"
        case .square:
            return "1:1"
        case .fourThree:
            return "4:3"
        case .sixteenNine:
            return "16:9"
        }
    }
}

public struct PhotoDimensions: Equatable {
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

public struct PhotoExportOptions: Equatable {
    public var aspect: PhotoAspectPreset
    /// Target width in pixels after cropping; height is derived from the cropped aspect ratio.
    public var width: Int
    public var format: PhotoOutputFormat
    public var quality: Double

    public init(
        aspect: PhotoAspectPreset = .original,
        width: Int,
        format: PhotoOutputFormat = .jpeg,
        quality: Double = 0.85
    ) {
        self.aspect = aspect
        self.width = width
        self.format = format
        self.quality = quality
    }
}

public struct PhotoExportResult: Equatable {
    public let dimensions: PhotoDimensions
    public let byteCount: Int
}

public enum PhotoToolError: Error, Equatable {
    case fileTooLarge
    case unsupportedType
    case invalidImage
    case tooManyPixels
    case invalidDimensions
    case writeFailed
}

/// Local-only photo crop and resize built on system ImageIO/CoreGraphics.
/// No network access, no hidden metadata copying, and the source file is never modified.
public enum PhotoTool {
    public static let maximumFileBytes = 40 * 1024 * 1024
    public static let maximumPixels = 64_000_000
    public static let maximumDimension = 12_000
    public static let minimumDimension = 16

    private static let allowedInputTypes: [UTType] = [.jpeg, .png, .heic, .heif, .tiff]

    public static let readableContentTypes: [UTType] = allowedInputTypes

    /// Validates untrusted input metadata before decoding.
    public static func validate(fileSize: Int, width: Int, height: Int) throws {
        guard fileSize > 0, fileSize <= maximumFileBytes else {
            throw PhotoToolError.fileTooLarge
        }
        guard width > 0, height > 0 else {
            throw PhotoToolError.invalidImage
        }
        guard Int64(width) * Int64(height) <= Int64(maximumPixels) else {
            throw PhotoToolError.tooManyPixels
        }
        guard width <= maximumDimension * 2, height <= maximumDimension * 2 else {
            throw PhotoToolError.tooManyPixels
        }
    }

    public static func inspect(url: URL) throws -> PhotoDimensions {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        guard let fileSize = values?.fileSize else { throw PhotoToolError.invalidImage }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            throw PhotoToolError.invalidImage
        }
        guard let typeIdentifier = CGImageSourceGetType(source) as String?,
              let type = UTType(typeIdentifier),
              allowedInputTypes.contains(where: { type.conforms(to: $0) })
        else {
            throw PhotoToolError.unsupportedType
        }
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = intValue(properties[kCGImagePropertyPixelWidth]),
              let height = intValue(properties[kCGImagePropertyPixelHeight])
        else {
            throw PhotoToolError.invalidImage
        }
        try validate(fileSize: fileSize, width: width, height: height)
        return PhotoDimensions(width: width, height: height)
    }

    /// Decodes the image, applies EXIF orientation and refuses files over the limits.
    public static func load(url: URL) throws -> CGImage {
        let dimensions = try inspect(url: url)
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            throw PhotoToolError.invalidImage
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: NSNumber(value: max(dimensions.width, dimensions.height)),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw PhotoToolError.invalidImage
        }
        guard image.width > 0, image.height > 0 else { throw PhotoToolError.invalidImage }
        guard Int64(image.width) * Int64(image.height) <= Int64(maximumPixels) else {
            throw PhotoToolError.tooManyPixels
        }
        return image
    }

    /// Centred crop rectangle in pixel coordinates for the chosen aspect preset.
    public static func cropRect(aspect: PhotoAspectPreset, imageSize: CGSize) -> CGRect {
        let width = max(imageSize.width, 1)
        let height = max(imageSize.height, 1)
        guard let ratio = aspect.ratio, ratio > 0 else {
            return CGRect(x: 0, y: 0, width: width, height: height)
        }
        let current = width / height
        var cropWidth = width
        var cropHeight = height
        if current > ratio {
            cropWidth = height * ratio
        } else if current < ratio {
            cropHeight = width / ratio
        }
        cropWidth = max(1, floor(cropWidth))
        cropHeight = max(1, floor(cropHeight))
        let x = floor((width - cropWidth) / 2)
        let y = floor((height - cropHeight) / 2)
        return CGRect(x: x, y: y, width: cropWidth, height: cropHeight)
    }

    public static func croppedSize(aspect: PhotoAspectPreset, imageWidth: Int, imageHeight: Int) -> PhotoDimensions {
        let rect = cropRect(
            aspect: aspect,
            imageSize: CGSize(width: CGFloat(imageWidth), height: CGFloat(imageHeight))
        )
        return PhotoDimensions(
            width: max(1, Int(rect.width.rounded())),
            height: max(1, Int(rect.height.rounded()))
        )
    }

    /// Target dimensions that preserve the cropped aspect ratio.
    public static func outputSize(croppedSize: PhotoDimensions, targetWidth: Int) throws -> PhotoDimensions {
        guard croppedSize.width > 0, croppedSize.height > 0 else {
            throw PhotoToolError.invalidDimensions
        }
        guard targetWidth >= minimumDimension, targetWidth <= maximumDimension else {
            throw PhotoToolError.invalidDimensions
        }
        let ratio = Double(croppedSize.height) / Double(croppedSize.width)
        let height = max(1, Int((Double(targetWidth) * ratio).rounded()))
        let output = PhotoDimensions(width: targetWidth, height: height)
        guard output.height >= 1, output.height <= maximumDimension, output.pixelCount <= Int64(maximumPixels) else {
            throw PhotoToolError.invalidDimensions
        }
        return output
    }

    /// Renders cropped and resized pixels without carrying source metadata forward.
    public static func render(
        image: CGImage,
        aspect: PhotoAspectPreset,
        targetWidth: Int
    ) throws -> CGImage {
        let rect = cropRect(
            aspect: aspect,
            imageSize: CGSize(width: image.width, height: image.height)
        )
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let crop = rect.integral.intersection(bounds)
        guard !crop.isEmpty, let cropped = image.cropping(to: crop) else {
            throw PhotoToolError.invalidDimensions
        }
        let croppedDims = PhotoDimensions(width: cropped.width, height: cropped.height)
        let output = try outputSize(croppedSize: croppedDims, targetWidth: targetWidth)
        if output.width == cropped.width && output.height == cropped.height {
            return cropped
        }
        guard let context = makeContext(
            width: output.width,
            height: output.height,
            hasAlpha: true
        ) else {
            throw PhotoToolError.invalidDimensions
        }
        context.interpolationQuality = .high
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: output.width, height: output.height))
        guard let resized = context.makeImage() else {
            throw PhotoToolError.invalidDimensions
        }
        return resized
    }

    /// Small preview image for the UI; respects the crop preset and never exceeds maxPixel.
    public static func preview(
        image: CGImage,
        aspect: PhotoAspectPreset,
        maxPixel: Int = 1000
    ) -> CGImage? {
        let cropped = croppedSize(aspect: aspect, imageWidth: image.width, imageHeight: image.height)
        let longest = max(cropped.width, cropped.height)
        guard longest > 0 else { return nil }
        let scale = min(1.0, Double(max(maxPixel, 64)) / Double(longest))
        let width = max(1, Int((Double(cropped.width) * scale).rounded()))
        return try? render(image: image, aspect: aspect, targetWidth: width)
    }

    public static func encode(_ image: CGImage, format: PhotoOutputFormat, quality: Double) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data as CFMutableData,
            format.contentType.identifier as CFString,
            1,
            nil
        ) else {
            throw PhotoToolError.writeFailed
        }
        var properties: [CFString: Any] = [:]
        if format.isLossy {
            properties[kCGImageDestinationLossyCompressionQuality] = min(max(quality, 0.05), 1.0)
        }
        let encodedImage: CGImage
        if format.supportsTransparency {
            encodedImage = image
        } else {
            // Flatten transparency onto white for JPEG output.
            guard let context = makeContext(width: image.width, height: image.height, hasAlpha: false) else {
                throw PhotoToolError.invalidDimensions
            }
            context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: image.width, height: image.height))
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            guard let flattened = context.makeImage() else {
                throw PhotoToolError.invalidDimensions
            }
            encodedImage = flattened
        }
        CGImageDestinationAddImage(destination, encodedImage, properties.isEmpty ? nil : properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw PhotoToolError.writeFailed
        }
        return data as Data
    }

    /// Processes `sourceURL` and writes a new file to `destinationURL`.
    /// The destination must differ from the source; the original is never overwritten.
    public static func export(
        sourceURL: URL,
        to destinationURL: URL,
        options: PhotoExportOptions
    ) throws -> PhotoExportResult {
        if sourceURL.standardizedFileURL == destinationURL.standardizedFileURL {
            throw PhotoToolError.writeFailed
        }
        let image = try load(url: sourceURL)
        let rendered = try render(image: image, aspect: options.aspect, targetWidth: options.width)
        let data = try encode(rendered, format: options.format, quality: options.quality)
        do {
            try data.write(to: destinationURL, options: .atomic)
        } catch {
            throw PhotoToolError.writeFailed
        }
        return PhotoExportResult(
            dimensions: PhotoDimensions(width: rendered.width, height: rendered.height),
            byteCount: data.count
        )
    }

    private static func makeContext(width: Int, height: Int, hasAlpha: Bool) -> CGContext? {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo: UInt32 = hasAlpha
            ? CGImageAlphaInfo.premultipliedLast.rawValue
            : CGImageAlphaInfo.noneSkipLast.rawValue
        return CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        )
    }

    private static func intValue(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let int = value as? Int { return int }
        return nil
    }
}
