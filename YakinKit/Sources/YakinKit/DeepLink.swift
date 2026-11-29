import Foundation

/// `yakin://` links used by widgets and notifications; handled by the app's DeepLinkRouter.
public enum DeepLink {
    public static let scheme = "yakin"

    public static let camera = URL(string: "\(scheme)://camera")!
    public static let memories = URL(string: "\(scheme)://memories")!

    public static func post(_ id: UUID) -> URL {
        URL(string: "\(scheme)://post/\(id.uuidString.lowercased())")!
    }

    public enum Destination: Equatable, Sendable {
        case camera
        case memories
        case post(UUID)
    }

    public static func destination(of url: URL) -> Destination? {
        guard url.scheme == scheme else { return nil }
        switch url.host {
        case "post": return UUID(uuidString: url.lastPathComponent).map(Destination.post)
        case "memories": return .memories
        case "camera": return .camera
        default: return nil
        }
    }
}
