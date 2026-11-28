import Foundation

/// Everything a widget needs to render, written to the App Group by the app and the
/// notification service extension, and read by the widget timeline providers.
///
/// Keep it small and flat: widgets decode it on every timeline reload.
/// New fields must be optional so older snapshots on disk keep decoding.
public struct WidgetSnapshot: Codable, Sendable, Equatable {
    /// Bump only for breaking changes. Readers ignore snapshots with a newer version.
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    /// When this snapshot was produced.
    public var generatedAt: Date
    public var pairing: PairingStatus
    public var me: Member?
    public var partner: Member?
    public var relationshipStart: LocalDate?
    /// The couple's shared time zone (IANA identifier). Day boundaries are computed in it.
    public var timeZoneIdentifier: String?
    /// The most recent post the partner sent to this user. Own posts never appear here.
    public var latestPartnerPost: PostSummary?

    public init(
        generatedAt: Date = .now,
        pairing: PairingStatus,
        me: Member? = nil,
        partner: Member? = nil,
        relationshipStart: LocalDate? = nil,
        timeZoneIdentifier: String? = nil,
        latestPartnerPost: PostSummary? = nil
    ) {
        self.schemaVersion = Self.currentSchemaVersion
        self.generatedAt = generatedAt
        self.pairing = pairing
        self.me = me
        self.partner = partner
        self.relationshipStart = relationshipStart
        self.timeZoneIdentifier = timeZoneIdentifier
        self.latestPartnerPost = latestPartnerPost
    }

    /// The couple's time zone, falling back to the device time zone.
    public var timeZone: TimeZone {
        timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? .current
    }

    /// "Together for N days" at `now`, or `nil` when no start date is set.
    public func daysTogether(at now: Date) -> Int? {
        relationshipStart.map { DayCounter.daysTogether(since: $0, at: now, in: timeZone) }
    }

    /// Equality ignoring `generatedAt`. Widget reloads are budgeted by the system, so writers
    /// skip the reload when only the timestamp would change.
    public func hasSameContent(as other: WidgetSnapshot?) -> Bool {
        guard var other else { return false }
        other.generatedAt = generatedAt
        return self == other
    }

    /// The neutral state used after signing out or ending the pairing.
    public static let empty = WidgetSnapshot(generatedAt: .distantPast, pairing: .unpaired)
}

public enum PairingStatus: String, Codable, Sendable, CaseIterable {
    /// Signed out, or signed in without an invite.
    case unpaired
    /// Invite sent, partner has not joined yet.
    case waitingForPartner
    case paired
}

public struct Member: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var displayName: String

    public init(id: UUID, displayName: String) {
        self.id = id
        self.displayName = displayName
    }
}

public enum PostKind: String, Codable, Sendable, CaseIterable {
    case photo
    case note
    case doodle
}

/// Paper colors for note cards. Raw values match `posts.note_style` in the database.
public enum NoteStyle: String, Codable, Sendable, CaseIterable {
    case peach
    case butter
    case sage
    case sky
    case lilac

    public static let `default`: NoteStyle = .peach
}

public struct PostSummary: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var senderID: UUID
    public var kind: PostKind
    /// Photo/doodle caption, or the note text for `.note`.
    public var caption: String?
    public var noteStyle: NoteStyle?
    /// File name inside the App Group thumbnail directory. `nil` for notes or when not downloaded yet.
    public var thumbnailFileName: String?
    public var isSurprise: Bool
    public var createdAt: Date

    public init(
        id: UUID,
        senderID: UUID,
        kind: PostKind,
        caption: String? = nil,
        noteStyle: NoteStyle? = nil,
        thumbnailFileName: String? = nil,
        isSurprise: Bool = false,
        createdAt: Date
    ) {
        self.id = id
        self.senderID = senderID
        self.kind = kind
        self.caption = caption
        self.noteStyle = noteStyle
        self.thumbnailFileName = thumbnailFileName
        self.isSurprise = isSurprise
        self.createdAt = createdAt
    }
}

// MARK: - Coding

extension WidgetSnapshot {
    public static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    public static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
