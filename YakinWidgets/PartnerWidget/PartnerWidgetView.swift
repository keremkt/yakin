import SwiftUI
import UIKit
import WidgetKit
import YakinKit
import YakinUI

struct PartnerWidgetView: View {
    let entry: PartnerEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetContentMargins) private var margins

    var body: some View {
        content
            .containerBackground(for: .widget) { background }
            .widgetURL(entry.post.map { DeepLink.post($0.id) } ?? DeepLink.camera)
    }

    // MARK: - States

    private enum DisplayState {
        case invite
        case waiting(days: Int?)
        case noPosts(days: Int?)
        case note(PostSummary, sender: String)
        case image(PostSummary, UIImage, sender: String)
        case imagePending(PostSummary, sender: String)
    }

    private var state: DisplayState {
        guard let snapshot = entry.snapshot else { return .invite }
        let days = snapshot.daysTogether(at: entry.date)
        switch snapshot.pairing {
        case .unpaired:
            return .invite
        case .waitingForPartner:
            return .waiting(days: days)
        case .paired:
            guard let post = snapshot.latestPartnerPost else { return .noPosts(days: days) }
            let sender = snapshot.partner?.displayName ?? ""
            switch post.kind {
            case .note:
                return .note(post, sender: sender)
            case .photo, .doodle:
                if let image = entry.image { return .image(post, image, sender: sender) }
                return .imagePending(post, sender: sender)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch state {
        case .invite:
            EmptyStateView(symbol: "heart.circle", message: "widget.empty.unpaired", days: nil)
                .padding(margins)
        case .waiting(let days):
            EmptyStateView(symbol: "hourglass", message: "widget.empty.waiting", days: days)
                .padding(margins)
        case .noPosts(let days):
            EmptyStateView(symbol: "camera", message: "widget.empty.noPosts", days: days)
                .padding(margins)
        case .note(let post, let sender):
            noteView(post, sender: sender)
        case .image(let post, let image, let sender):
            photoView(post, image: image, sender: sender)
        case .imagePending(let post, let sender):
            // The thumbnail has not been downloaded yet (e.g. the notification extension was cut short).
            if post.kind == .doodle {
                EmptyStateView(symbol: "scribble", message: "widget.doodle.pending \(sender)", days: nil)
                    .padding(margins)
            } else {
                EmptyStateView(symbol: "photo", message: "widget.photo.pending \(sender)", days: nil)
                    .padding(margins)
            }
        }
    }

    @ViewBuilder
    private var background: some View {
        switch state {
        case .note(let post, _):
            (post.noteStyle ?? .default).paperColor
        case .image:
            Color.black
        default:
            YakinColor.surface
        }
    }

    // MARK: - Post layouts

    private func photoView(_ post: PostSummary, image: UIImage, sender: String) -> some View {
        Image(uiImage: image)
            .resizable()
            // Keep photos in full color on the tinted / clear home screen.
            .widgetAccentedRenderingMode(.fullColor)
            .scaledToFill()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .bottom, endPoint: .top)
                    .frame(maxHeight: 90)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    if family != .systemSmall, let caption = post.caption, !caption.isEmpty {
                        Text(verbatim: caption)
                            .font(YakinFont.callout.weight(.medium))
                            .lineLimit(2)
                    }
                    byline(post, sender: sender)
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.3), radius: 4)
                .padding(margins)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("widget.photo.accessibility \(sender)"))
    }

    private func noteView(_ post: PostSummary, sender: String) -> some View {
        VStack(alignment: .leading, spacing: YakinSpacing.xs) {
            // The widget margins replace the card's own padding; the paper is the container background.
            NoteCardView(text: post.caption ?? "", style: post.noteStyle ?? .default, fillsContainer: true, contentPadding: 0)
            byline(post, sender: sender)
                .foregroundStyle(NoteStyle.inkColor.opacity(0.65))
        }
        .padding(margins)
    }

    private func byline(_ post: PostSummary, sender: String) -> some View {
        HStack(spacing: 4) {
            Text(verbatim: sender)
                .fontWeight(.semibold)
                .widgetAccentable()
            Text(verbatim: "·")
            Text(verbatim: relativeTime(since: post.createdAt))
        }
        .font(YakinFont.caption)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    @Environment(\.locale) private var locale

    /// "2 dk. önce" relative to the entry date (not the wall clock: WidgetKit renders entries ahead of time).
    private func relativeTime(since date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.unitsStyle = .abbreviated
        formatter.dateTimeStyle = .named
        // Under a minute reads "now" rather than "in 0 sec." / "0 sn. önce".
        let reference = max(entry.date, date)
        return formatter.localizedString(for: date, relativeTo: reference.timeIntervalSince(date) < 60 ? date : reference)
    }
}

/// Designed empty and waiting states (CLAUDE.md §5.5): never a blank widget.
private struct EmptyStateView: View {
    let symbol: String
    let message: LocalizedStringKey
    let days: Int?

    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: YakinSpacing.xs) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(YakinColor.accent)
                .widgetAccentable()
            Spacer(minLength: 0)
            if let days {
                Text("widget.daysTogether \(days)")
                    .font(YakinFont.counter(family == .systemSmall ? .headline : .title2))
                    .foregroundStyle(YakinColor.textPrimary)
                    .widgetAccentable()
                    .contentTransition(.numericText())
            }
            Text(message)
                .font(family == .systemSmall ? YakinFont.footnote : YakinFont.callout)
                .foregroundStyle(YakinColor.textSecondary)
                .lineLimit(4)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - Previews

private enum PreviewEntries {
    static var photo: UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 600, height: 600)).image { context in
            let colors = [UIColor(red: 1, green: 0.7, blue: 0.54, alpha: 1).cgColor, UIColor(red: 0.9, green: 0.28, blue: 0.3, alpha: 1).cgColor]
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1])!
            context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 600, y: 600), options: [])
        }
    }

    static var note: PartnerEntry {
        PartnerEntry(date: .now, snapshot: SampleData.pairedSnapshot(), image: nil)
    }

    static var photoEntry: PartnerEntry {
        PartnerEntry(
            date: .now,
            snapshot: SampleData.pairedSnapshot(latestPartnerPost: SampleData.photoPost(thumbnailFileName: "preview.jpg")),
            image: photo
        )
    }

    static var pending: PartnerEntry {
        PartnerEntry(date: .now, snapshot: SampleData.pairedSnapshot(latestPartnerPost: SampleData.photoPost()), image: nil)
    }

    static var noPosts: PartnerEntry {
        PartnerEntry(date: .now, snapshot: SampleData.pairedSnapshot(latestPartnerPost: nil), image: nil)
    }

    static var waiting: PartnerEntry {
        PartnerEntry(date: .now, snapshot: SampleData.waitingSnapshot, image: nil)
    }

    static var unpaired: PartnerEntry {
        PartnerEntry(date: .now, snapshot: nil, image: nil)
    }
}

#Preview("Small", as: .systemSmall) {
    PartnerWidget()
} timeline: {
    PreviewEntries.photoEntry
    PreviewEntries.note
    PreviewEntries.pending
    PreviewEntries.noPosts
    PreviewEntries.waiting
    PreviewEntries.unpaired
}

#Preview("Medium", as: .systemMedium) {
    PartnerWidget()
} timeline: {
    PreviewEntries.photoEntry
    PreviewEntries.note
    PreviewEntries.waiting
}

#Preview("Large", as: .systemLarge) {
    PartnerWidget()
} timeline: {
    PreviewEntries.photoEntry
    PreviewEntries.note
}
