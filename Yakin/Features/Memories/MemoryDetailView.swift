import SwiftUI
import YakinFeatures
import YakinKit
import YakinUI

/// Full-screen post. Photos stay sharp and full color: no glass over content (CLAUDE.md §5.4).
struct MemoryDetailView: View {
    let post: Post
    let model: MemoriesModel?
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionModel.self) private var session
    @State private var imageURL: URL?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                switch post.kind {
                case .note:
                    NoteCardView(text: post.caption ?? "", style: post.noteStyle ?? .default, signature: senderName)
                        .padding(YakinSpacing.l)
                        .frame(maxHeight: .infinity)
                case .photo, .doodle:
                    AsyncImage(url: imageURL) { image in
                        image.resizable().scaledToFit()
                    } placeholder: {
                        ProgressView().tint(.white)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(post.kind == .note ? YakinColor.bg : Color.black)
            .ignoresSafeArea()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .frame(width: 44, height: 44)
                    .yakinGlass(in: .circle, interactive: true)
            }
            .accessibilityLabel(Text("common.close"))
            .padding(YakinSpacing.m)
        }
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 2) {
                if post.kind != .note, let caption = post.caption {
                    Text(verbatim: caption).font(YakinFont.headline)
                }
                Text("memory.byline \(senderName) \(post.createdAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(YakinFont.footnote)
            }
            .foregroundStyle(post.kind == .note ? YakinColor.textSecondary : .white)
            .shadow(color: .black.opacity(post.kind == .note ? 0 : 0.4), radius: 4)
            .padding(YakinSpacing.l)
        }
        .task {
            if post.kind != .note { imageURL = await model?.fullImageURL(for: post) }
        }
    }

    private var senderName: String {
        post.senderID == session.me?.id ? (session.me?.displayName ?? "") : (session.partner?.displayName ?? "")
    }
}
