import Foundation

/// Pure transitions of the widget snapshot. Used by the app (after loading from the backend)
/// and by the notification service extension (after a push), so both write the same shape.
public enum SnapshotReducer {
    /// Full snapshot from backend state, as the app sees it.
    public static func snapshot(
        me: Profile?,
        couple: Couple?,
        partner: Profile?,
        latestPartnerPost: PostSummary?,
        now: Date = .now
    ) -> WidgetSnapshot {
        guard let me else { return .empty }
        guard let couple, couple.status != .ended else {
            return WidgetSnapshot(generatedAt: now, pairing: .unpaired, me: me.member)
        }
        let pairing: PairingStatus = couple.status == .active ? .paired : .waitingForPartner
        return WidgetSnapshot(
            generatedAt: now,
            pairing: pairing,
            me: me.member,
            partner: pairing == .paired ? partner?.member : nil,
            relationshipStart: couple.relationshipStart,
            timeZoneIdentifier: couple.timeZoneIdentifier,
            latestPartnerPost: pairing == .paired ? latestPartnerPost : nil
        )
    }

    /// Applies a push to the snapshot on disk. `thumbnailFileName` is set when the extension
    /// downloaded the thumbnail. Older posts never replace newer ones (pushes can arrive out of order).
    public static func applying(_ push: PushPayload, to snapshot: WidgetSnapshot, thumbnailFileName: String? = nil, now: Date = .now) -> WidgetSnapshot {
        var next = snapshot
        switch push {
        case .post(let postPush):
            if let current = snapshot.latestPartnerPost, current.createdAt > postPush.post.createdAt {
                return snapshot
            }
            var post = postPush.post
            post.thumbnailFileName = thumbnailFileName
            next.latestPartnerPost = post
            next.pairing = .paired
            if next.partner?.id != post.senderID || next.partner?.displayName != postPush.senderName {
                next.partner = Member(id: post.senderID, displayName: postPush.senderName)
            }
        case .partnerJoined(_, let partner):
            next.pairing = .paired
            next.partner = partner
        case .coupleEnded:
            return WidgetSnapshot(generatedAt: now, pairing: .unpaired, me: snapshot.me)
        }
        next.generatedAt = now
        return next
    }

    /// Keeps a richer local value when the backend reload has not caught up yet: if the snapshot
    /// on disk has a newer partner post (from a push) than the one just fetched, keep it.
    public static func merging(fresh: WidgetSnapshot, onDisk: WidgetSnapshot?) -> WidgetSnapshot {
        guard
            fresh.pairing == .paired,
            let disk = onDisk?.latestPartnerPost,
            disk.senderID == fresh.partner?.id
        else { return fresh }
        var merged = fresh
        if let freshPost = fresh.latestPartnerPost {
            if disk.createdAt > freshPost.createdAt {
                merged.latestPartnerPost = disk
            } else if disk.id == freshPost.id, freshPost.thumbnailFileName == nil {
                merged.latestPartnerPost?.thumbnailFileName = disk.thumbnailFileName
            }
        } else {
            merged.latestPartnerPost = disk
        }
        return merged
    }
}
