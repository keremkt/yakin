import Foundation

/// The `yakin` dictionary of a push (supabase/functions/_shared/payloads.ts).
/// Read by the notification service extension and by the app when a push arrives.
public enum PushPayload: Sendable, Equatable {
    case post(PostPush)
    case partnerJoined(coupleID: UUID, partner: Member)
    case coupleEnded(coupleID: UUID)

    public struct PostPush: Sendable, Equatable {
        public var post: PostSummary
        public var senderName: String
        /// Short-lived signed URL of the widget thumbnail (photos and doodles).
        public var thumbnailURL: URL?
        /// Whether the recipient allows content previews on the lock screen.
        public var preview: Bool
    }

    /// Decodes from a notification's `userInfo`.
    public init?(userInfo: [AnyHashable: Any]) {
        guard
            let yakin = userInfo["yakin"],
            JSONSerialization.isValidJSONObject(yakin),
            let data = try? JSONSerialization.data(withJSONObject: yakin)
        else { return nil }
        self.init(yakinJSON: data)
    }

    /// Decodes from a complete APNs payload (`{"aps": …, "yakin": …}`).
    public init?(apnsPayload data: Data) {
        guard
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let yakin = object["yakin"],
            let yakinData = try? JSONSerialization.data(withJSONObject: yakin)
        else { return nil }
        self.init(yakinJSON: yakinData)
    }

    init?(yakinJSON data: Data) {
        guard let raw = try? JSONDecoder.yakinBackend().decode(Raw.self, from: data), raw.v <= 1 else { return nil }
        switch raw.type {
        case "post":
            guard let post = raw.post else { return nil }
            self = .post(PostPush(
                post: PostSummary(
                    id: post.id,
                    senderID: post.senderID,
                    kind: post.kind,
                    caption: post.caption,
                    noteStyle: post.noteStyle.flatMap(NoteStyle.init(rawValue:)),
                    thumbnailFileName: nil,
                    isSurprise: post.isSurprise,
                    createdAt: post.createdAt
                ),
                senderName: raw.senderName ?? "",
                thumbnailURL: raw.thumbURL.flatMap(URL.init(string:)),
                preview: raw.preview ?? true
            ))
        case "partner_joined":
            guard let coupleID = raw.coupleID, let partner = raw.partner else { return nil }
            self = .partnerJoined(coupleID: coupleID, partner: Member(id: partner.id, displayName: partner.name))
        case "couple_ended":
            guard let coupleID = raw.coupleID else { return nil }
            self = .coupleEnded(coupleID: coupleID)
        default:
            return nil
        }
    }

    private struct Raw: Decodable {
        var v: Int
        var type: String
        var post: RawPost?
        var senderName: String?
        var thumbURL: String?
        var preview: Bool?
        var coupleID: UUID?
        var partner: RawPartner?

        enum CodingKeys: String, CodingKey {
            case v, type, post, preview, partner
            case senderName = "sender_name"
            case thumbURL = "thumb_url"
            case coupleID = "couple_id"
        }
    }

    private struct RawPost: Decodable {
        var id: UUID
        var senderID: UUID
        var kind: PostKind
        var caption: String?
        var noteStyle: String?
        var isSurprise: Bool
        var createdAt: Date

        enum CodingKeys: String, CodingKey {
            case id, kind, caption
            case senderID = "sender_id"
            case noteStyle = "note_style"
            case isSurprise = "is_surprise"
            case createdAt = "created_at"
        }
    }

    private struct RawPartner: Decodable {
        var id: UUID
        var name: String
    }
}
