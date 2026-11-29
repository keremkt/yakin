import Foundation
import ImageIO
import UniformTypeIdentifiers
import YakinFeatures
import YakinKit

/// Turns a captured or picked image (HEIC, JPEG, PNG) into the two JPEGs we upload:
/// a full image (long edge 2048) and the widget thumbnail (long edge 1000, < 200 KB).
///
/// Re-encoding drops all metadata, including GPS location, before anything leaves the phone.
struct ImageProcessor: ImageProcessing {
    enum ProcessingError: Error {
        case unreadableImage
        case encodingFailed
    }

    func prepare(_ imageData: Data) async throws -> PreparedImage {
        // ImageIO work is CPU-bound; keep it off the main actor.
        try await Task.detached(priority: .userInitiated) {
            guard let source = CGImageSourceCreateWithData(imageData as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else {
                throw ProcessingError.unreadableImage
            }
            guard
                let full = Self.downsample(source, maxPixelSize: ImageSizing.fullLongEdge),
                let thumb = Self.downsample(source, maxPixelSize: ImageSizing.thumbnailLongEdge),
                let fullJPEG = Self.jpeg(full, quality: 0.85),
                let thumbJPEG = ImageSizing.encodeFitting(maxBytes: ImageSizing.thumbnailMaxBytes, encode: { Self.jpeg(thumb, quality: $0) })
            else { throw ProcessingError.encodingFailed }
            return PreparedImage(full: fullJPEG, thumbnail: thumbJPEG)
        }.value
    }

    /// Decodes at most `maxPixelSize` on the long edge, applying the EXIF orientation.
    static func downsample(_ source: CGImageSource, maxPixelSize: Int) -> CGImage? {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ] as [CFString: Any] as CFDictionary
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
    }

    static func jpeg(_ image: CGImage, quality: Double) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}
