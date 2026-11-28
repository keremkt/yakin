import Foundation

/// Mock data for SwiftUI previews, the widget gallery placeholder and the debug demo screen.
public enum SampleData {
    public static let meID = UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!
    public static let partnerID = UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!

    public static let me = Member(id: meID, displayName: "Deniz")
    public static let partner = Member(id: partnerID, displayName: "Elif")
    public static let relationshipStart = LocalDate(year: 2024, month: 7, day: 27)!

    public static func notePost(
        text: String = "Bugün seni çok özledim. Akşam ararım 🌙",
        style: NoteStyle = .peach,
        createdAt: Date = .now.addingTimeInterval(-120)
    ) -> PostSummary {
        PostSummary(
            id: UUID(uuidString: "00000000-0000-0000-0000-0000000000C1")!,
            senderID: partnerID,
            kind: .note,
            caption: text,
            noteStyle: style,
            createdAt: createdAt
        )
    }

    public static func photoPost(
        thumbnailFileName: String? = nil,
        caption: String? = "kahve molası ☕️",
        createdAt: Date = .now.addingTimeInterval(-300)
    ) -> PostSummary {
        PostSummary(
            id: UUID(uuidString: "00000000-0000-0000-0000-0000000000C2")!,
            senderID: partnerID,
            kind: .photo,
            caption: caption,
            thumbnailFileName: thumbnailFileName,
            createdAt: createdAt
        )
    }

    public static func pairedSnapshot(latestPartnerPost: PostSummary? = notePost()) -> WidgetSnapshot {
        WidgetSnapshot(
            pairing: .paired,
            me: me,
            partner: partner,
            relationshipStart: relationshipStart,
            timeZoneIdentifier: "Europe/Istanbul",
            latestPartnerPost: latestPartnerPost
        )
    }

    public static let waitingSnapshot = WidgetSnapshot(
        pairing: .waitingForPartner,
        me: me,
        relationshipStart: relationshipStart,
        timeZoneIdentifier: "Europe/Istanbul"
    )
}
