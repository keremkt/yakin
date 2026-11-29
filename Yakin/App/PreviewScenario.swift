import Foundation
import YakinFeatures
import YakinKit

/// Seed data for SwiftUI previews (CLAUDE.md rule 9).
enum PreviewScenario {
    case signedOut
    case needsProfile
    case waiting
    case paired

    static let meID = SampleData.meID
    static let partnerID = SampleData.partnerID
    static let coupleID = UUID(uuidString: "00000000-0000-0000-0000-0000000000CC")!

    func backend() -> InMemoryBackend {
        let me = Profile(id: Self.meID, displayName: "Deniz")
        let partner = Profile(id: Self.partnerID, displayName: "Elif")
        switch self {
        case .signedOut:
            return InMemoryBackend()
        case .needsProfile:
            return InMemoryBackend(userID: Self.meID)
        case .waiting:
            return InMemoryBackend(
                userID: Self.meID,
                profiles: [me],
                couple: Couple(id: Self.coupleID, userA: Self.meID, status: .pending, relationshipStart: SampleData.relationshipStart)
            )
        case .paired:
            let couple = Couple(id: Self.coupleID, userA: Self.meID, userB: Self.partnerID, status: .active, relationshipStart: SampleData.relationshipStart)
            let posts = [
                Post(id: UUID(), coupleID: Self.coupleID, senderID: Self.partnerID, kind: .note, caption: "Akşam ararım 🌙", noteStyle: .sage, createdAt: .now.addingTimeInterval(-300)),
                Post(id: UUID(), coupleID: Self.coupleID, senderID: Self.meID, kind: .note, caption: "Seni düşünüyorum", noteStyle: .butter, createdAt: .now.addingTimeInterval(-86_400)),
                Post(id: UUID(), coupleID: Self.coupleID, senderID: Self.partnerID, kind: .note, caption: "Günaydın ☀️", noteStyle: .peach, createdAt: .now.addingTimeInterval(-40 * 86_400)),
            ]
            return InMemoryBackend(userID: Self.meID, profiles: [me, partner], couple: couple, posts: posts)
        }
    }
}
