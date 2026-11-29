import Foundation
import Observation
import YakinKit

enum AppTab: Hashable {
    case camera, memories, us
}

/// Handles `yakin://` links from widgets and notifications (see `DeepLink`).
@MainActor
@Observable
final class DeepLinkRouter {
    var tab: AppTab = .camera
    /// Set by a link; the memories screen opens it once loaded, then clears it.
    var pendingPostID: UUID?

    func handle(_ url: URL) {
        switch DeepLink.destination(of: url) {
        case .post(let id): openPost(id)
        case .memories: tab = .memories
        case .camera: tab = .camera
        case nil: break
        }
    }

    func openPost(_ id: UUID) {
        pendingPostID = id
        tab = .memories
    }
}
