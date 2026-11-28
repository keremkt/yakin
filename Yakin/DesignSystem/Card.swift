import SwiftUI
import YakinUI

/// A content container on the `surface` color with 28 pt continuous corners.
struct Card<Content: View>: View {
    private let raised: Bool
    private let content: Content

    init(raised: Bool = false, @ViewBuilder content: () -> Content) {
        self.raised = raised
        self.content = content()
    }

    var body: some View {
        content
            .padding(YakinSpacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(raised ? YakinColor.surfaceRaised : YakinColor.surface, in: .yakinCard)
    }
}

#Preview("Card") {
    VStack(spacing: YakinSpacing.m) {
        Card {
            VStack(alignment: .leading, spacing: YakinSpacing.xxs) {
                Text("gallery.counter.caption").font(YakinFont.footnote).foregroundStyle(YakinColor.textSecondary)
                Text(verbatim: "487").font(YakinFont.counter()).foregroundStyle(YakinColor.textPrimary)
            }
        }
        Card(raised: true) {
            Text("app.tagline").font(YakinFont.body)
        }
    }
    .padding()
    .background(YakinColor.bg)
}
