import ImageIO
import UIKit

/// Decodes images straight to the size the widget draws them at.
///
/// Widget extensions have a small memory budget (tens of MB). Decoding a full image with
/// `UIImage(contentsOfFile:)` and scaling it in SwiftUI can exceed it; ImageIO thumbnails
/// decode only the pixels needed.
enum ImageDownsampler {
    static func image(at url: URL, maxPixelSize: Int) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, maxPixelSize),
        ] as [CFString: Any] as CFDictionary
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    /// Pixel size for a widget of `displaySize` points: 3x scale, capped at the thumbnail size.
    static func maxPixelSize(for displaySize: CGSize) -> Int {
        min(1000, Int((max(displaySize.width, displaySize.height) * 3).rounded(.up)))
    }
}
