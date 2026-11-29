import SwiftUI
import YakinFeatures
import YakinKit
import YakinUI

/// Top of the camera: the partner's latest post and when it arrived.
struct PartnerStrip: View {
    @Environment(SessionModel.self) private var session
    @Environment(DeepLinkRouter.self) private var router

    var body: some View {
        HStack(spacing: YakinSpacing.s) {
            Text(verbatim: String(session.partner?.displayName.prefix(1) ?? "·"))
                .font(YakinFont.headline)
                .frame(width: 40, height: 40)
                .background(YakinColor.accentSoft, in: .circle)
                .foregroundStyle(YakinColor.textPrimary)

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: session.partner?.displayName ?? "")
                    .font(YakinFont.headline)
                    .foregroundStyle(YakinColor.textPrimary)
                if let post = session.latestPartnerPost {
                    HStack(spacing: 4) {
                        Text(post.kind == .note ? LocalizedStringKey("strip.sentNote") : LocalizedStringKey("strip.sentPhoto"))
                        Text(verbatim: "·")
                        RelativeTimeText(date: post.createdAt)
                    }
                    .font(YakinFont.footnote)
                    .foregroundStyle(YakinColor.textSecondary)
                } else {
                    Text("strip.nothingYet")
                        .font(YakinFont.footnote)
                        .foregroundStyle(YakinColor.textSecondary)
                }
            }
            Spacer()
        }
        .contentShape(.rect)
        .onTapGesture {
            if let post = session.latestPartnerPost { router.openPost(post.id) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
