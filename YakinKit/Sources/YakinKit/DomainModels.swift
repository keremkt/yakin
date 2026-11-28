import Foundation

// Rows as the API returns them. Property names follow Swift style; CodingKeys map the
// snake_case columns from supabase/migrations.

public struct Profile: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var displayName: String
    public var avatarPath: String?
    public var locale: String
    public var notificationPreview: Bool

    public init(id: UUID, displayName: String, avatarPath: String? = nil, locale: String = "tr", notificationPreview: Bool = true) {
        self.id = id
        self.displayName = displayName
        self.avatarPath = avatarPath
        self.locale = locale
        self.notificationPreview = notificationPreview
    }

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case avatarPath = "avatar_path"
        case locale
        case notificationPreview = "notification_preview"
    }

    public var member: Member { Member(id: id, displayName: displayName) }
}

public enum CoupleStatus: String, Codable, Sendable {
    case pending, active, ended
}

public struct Couple: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var userA: UUID
    public var userB: UUID?
    public var status: CoupleStatus
    public var relationshipStart: LocalDate?
    public var timeZoneIdentifier: String
    public var pairedAt: Date?
    public var createdAt: Date

    public init(
        id: UUID,
        userA: UUID,
        userB: UUID? = nil,
        status: CoupleStatus,
        relationshipStart: LocalDate? = nil,
        timeZoneIdentifier: String = "Europe/Istanbul",
        pairedAt: Date? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.userA = userA
        self.userB = userB
        self.status = status
        self.relationshipStart = relationshipStart
        self.timeZoneIdentifier = timeZoneIdentifier
        self.pairedAt = pairedAt
        self.createdAt = createdAt
    }

    enum CodingKeys: String, CodingKey {
        case id
        case userA = "user_a"
        case userB = "user_b"
        case status
        case relationshipStart = "relationship_start"
        case timeZoneIdentifier = "timezone"
        case pairedAt = "paired_at"
        case createdAt = "created_at"
    }

    /// The other member, if they joined.
    public func partnerID(of userID: UUID) -> UUID? {
        userA == userID ? userB : userA
    }

    public var timeZone: TimeZone { TimeZone(identifier: timeZoneIdentifier) ?? .current }
}

public struct Invite: Codable, Sendable, Equatable {
    public var code: String
    public var expiresAt: Date
    public var coupleID: UUID

    public init(code: String, expiresAt: Date, coupleID: UUID) {
        self.code = code
        self.expiresAt = expiresAt
        self.coupleID = coupleID
    }

    enum CodingKeys: String, CodingKey {
        case code
        case expiresAt = "expires_at"
        case coupleID = "couple_id"
    }
}

public struct Post: Codable, Sendable, Equatable, Identifiable, Hashable {
    public var id: UUID
    public var coupleID: UUID
    public var senderID: UUID
    public var kind: PostKind
    public var mediaPath: String?
    public var thumbPath: String?
    public var caption: String?
    public var noteStyle: NoteStyle?
    public var isSurprise: Bool
    public var openedAt: Date?
    public var createdAt: Date

    public init(
        id: UUID,
        coupleID: UUID,
        senderID: UUID,
        kind: PostKind,
        mediaPath: String? = nil,
        thumbPath: String? = nil,
        caption: String? = nil,
        noteStyle: NoteStyle? = nil,
        isSurprise: Bool = false,
        openedAt: Date? = nil,
        createdAt: Date
    ) {
        self.id = id
        self.coupleID = coupleID
        self.senderID = senderID
        self.kind = kind
        self.mediaPath = mediaPath
        self.thumbPath = thumbPath
        self.caption = caption
        self.noteStyle = noteStyle
        self.isSurprise = isSurprise
        self.openedAt = openedAt
        self.createdAt = createdAt
    }

    enum CodingKeys: String, CodingKey {
        case id
        case coupleID = "couple_id"
        case senderID = "sender_id"
        case kind
        case mediaPath = "media_path"
        case thumbPath = "thumb_path"
        case caption
        case noteStyle = "note_style"
        case isSurprise = "is_surprise"
        case openedAt = "opened_at"
        case createdAt = "created_at"
    }

    /// The widget's view of this post.
    public func summary(thumbnailFileName: String? = nil) -> PostSummary {
        PostSummary(
            id: id,
            senderID: senderID,
            kind: kind,
            caption: caption,
            noteStyle: noteStyle,
            thumbnailFileName: thumbnailFileName,
            isSurprise: isSurprise,
            createdAt: createdAt
        )
    }
}

/// Storage object names; must match the policies in supabase/migrations/*_storage.sql.
public enum StoragePath {
    public static let bucket = "media"

    public static func fullImage(coupleID: UUID, postID: UUID) -> String {
        "couples/\(coupleID.uuidString.lowercased())/posts/\(postID.uuidString.lowercased())/full.jpg"
    }

    public static func thumbnail(coupleID: UUID, postID: UUID) -> String {
        "couples/\(coupleID.uuidString.lowercased())/posts/\(postID.uuidString.lowercased())/thumb.jpg"
    }

    public static func avatar(userID: UUID) -> String {
        "users/\(userID.uuidString.lowercased())/avatar.jpg"
    }
}
