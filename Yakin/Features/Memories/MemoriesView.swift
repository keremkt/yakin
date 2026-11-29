import SwiftUI
import YakinFeatures
import YakinKit
import YakinUI

/// Anılar: month sections, newest first; tap opens full screen (CLAUDE.md §6.3).
struct MemoriesView: View {
    @Environment(SessionModel.self) private var session
    @Environment(DeepLinkRouter.self) private var router
    @State private var model: MemoriesModel?
    @State private var selected: Post?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 3)

    var body: some View {
        NavigationStack {
            Group {
                if let model {
                    content(model)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("tab.memories")
            .yakinScreen()
        }
        .task {
            if model == nil { model = MemoriesModel(session: session) }
            await model?.reload()
            openPendingPost()
        }
        .onChange(of: router.pendingPostID) { _, _ in
            Task {
                await model?.reload()
                openPendingPost()
            }
        }
        .fullScreenCover(item: $selected) { post in
            MemoryDetailView(post: post, model: model)
        }
    }

    @ViewBuilder
    private func content(_ model: MemoriesModel) -> some View {
        let sections = model.sections(timeZone: session.couple?.timeZone ?? .current)
        if sections.isEmpty && !model.isLoading {
            ContentUnavailableView {
                Label("memories.empty.title", systemImage: "photo.stack")
            } description: {
                Text("memories.empty.subtitle")
            }
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: YakinSpacing.l, pinnedViews: .sectionHeaders) {
                    ForEach(sections) { section in
                        Section {
                            LazyVGrid(columns: columns, spacing: 4) {
                                ForEach(section.posts) { post in
                                    MemoryTile(post: post, thumbnailURL: post.thumbPath.flatMap { model.thumbnailURLs[$0] })
                                        .onTapGesture { selected = post }
                                        .onAppear {
                                            if post.id == model.posts.last?.id { Task { await model.loadMore() } }
                                        }
                                }
                            }
                        } header: {
                            Text(section.month.startOfDay(in: .current), format: .dateTime.month(.wide).year())
                                .font(YakinFont.title2)
                                .foregroundStyle(YakinColor.textPrimary)
                                .padding(.vertical, YakinSpacing.xs)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(YakinColor.bg)
                        }
                    }
                    if model.isLoading { ProgressView().frame(maxWidth: .infinity) }
                }
                .padding(.horizontal, YakinSpacing.s)
            }
            .refreshable { await model.reload() }
        }
    }

    private func openPendingPost() {
        guard let id = router.pendingPostID, let post = model?.posts.first(where: { $0.id == id }) else { return }
        selected = post
        router.pendingPostID = nil
    }
}

private struct MemoryTile: View {
    let post: Post
    let thumbnailURL: URL?

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                switch post.kind {
                case .note:
                    Text(verbatim: post.caption ?? "")
                        .font(YakinFont.note(.caption))
                        .foregroundStyle(NoteStyle.inkColor)
                        .lineLimit(5)
                        .padding(YakinSpacing.xs)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background((post.noteStyle ?? .default).paperColor)
                case .photo, .doodle:
                    AsyncImage(url: thumbnailURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        YakinColor.surfaceRaised
                    }
                }
            }
            .clipShape(.rect(cornerRadius: YakinRadius.small, style: .continuous))
            .contentShape(.rect)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(post.kind == .note ? LocalizedStringKey("memories.note") : LocalizedStringKey("memories.photo")))
            .accessibilityValue(Text(post.createdAt, format: .dateTime.day().month().year()))
            .accessibilityAddTraits(.isButton)
    }
}

#Preview {
    let environment = AppEnvironment.preview(.paired)
    MemoriesView()
        .environment(environment.session)
        .environment(environment.router)
        .task { await environment.session.refresh() }
}
