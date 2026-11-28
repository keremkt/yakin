import Foundation

/// Size rules for uploads (CLAUDE.md §4.3 step 1).
public enum ImageSizing {
    /// Full image shown in the app.
    public static let fullLongEdge = 2048
    /// Widget thumbnail: long edge ~1000 px.
    public static let thumbnailLongEdge = 1000
    /// Widget thumbnails should stay under ~200 KB.
    public static let thumbnailMaxBytes = 200_000
    /// JPEG qualities tried in order until the thumbnail fits.
    public static let thumbnailQualities: [Double] = [0.82, 0.72, 0.62, 0.52, 0.42]

    /// Scales `width × height` so the long edge is at most `maxLongEdge`; never upscales.
    public static func scaledSize(width: Int, height: Int, maxLongEdge: Int) -> (width: Int, height: Int) {
        guard width > 0, height > 0 else { return (0, 0) }
        let longEdge = max(width, height)
        guard longEdge > maxLongEdge else { return (width, height) }
        let scale = Double(maxLongEdge) / Double(longEdge)
        return (max(1, Int((Double(width) * scale).rounded())), max(1, Int((Double(height) * scale).rounded())))
    }

    /// Encodes at decreasing quality until the result fits `maxBytes`; returns the last attempt otherwise.
    public static func encodeFitting(
        maxBytes: Int,
        qualities: [Double] = thumbnailQualities,
        encode: (Double) -> Data?
    ) -> Data? {
        var last: Data?
        for quality in qualities {
            guard let data = encode(quality) else { continue }
            if data.count <= maxBytes { return data }
            last = data
        }
        return last
    }
}
