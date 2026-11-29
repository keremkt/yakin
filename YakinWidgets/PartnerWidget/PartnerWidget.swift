import SwiftUI
import UIKit
import WidgetKit
import YakinKit

/// Home screen widget showing the partner's latest photo, note or doodle.
struct PartnerWidget: Widget {
    var body: some WidgetConfiguration {
        Self.configuration()
    }

    static func configuration() -> some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.partner, provider: PartnerTimelineProvider()) { entry in
            PartnerWidgetView(entry: entry)
        }
        .configurationDisplayName("widget.partner.name")
        .description("widget.partner.description")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        // Photos run edge to edge; text states add their own padding.
        .contentMarginsDisabled()
    }
}

/// Same widget with WidgetKit push updates (iOS 26+).
@available(iOS 26.0, *)
struct PartnerWidgetWithPush: Widget {
    var body: some WidgetConfiguration {
        PartnerWidget.configuration()
            .pushHandler(YakinWidgetPushHandler.self)
    }
}

struct PartnerEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
    /// Pre-decoded, downsampled thumbnail for photo/doodle posts.
    let image: UIImage?

    var post: PostSummary? { snapshot?.latestPartnerPost }
}

struct PartnerTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> PartnerEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (PartnerEntry) -> Void) {
        // The widget gallery shows sample content until the user has real data.
        let entry = makeEntries(in: context, now: .now).first
        completion(context.isPreview && entry?.snapshot?.pairing != .paired ? .placeholder : entry ?? .placeholder)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PartnerEntry>) -> Void) {
        completion(Timeline(entries: makeEntries(in: context, now: .now), policy: .atEnd))
    }

    private func makeEntries(in context: Context, now: Date) -> [PartnerEntry] {
        let store = WidgetDataSource.makeStore()
        let snapshot = WidgetDataSource.loadSnapshot(from: store)
        let image = loadImage(for: snapshot?.latestPartnerPost, from: store, displaySize: context.displaySize)
        let dates = WidgetRefreshSchedule.entryDates(
            now: now,
            postDate: snapshot?.latestPartnerPost?.createdAt,
            timeZone: snapshot?.timeZone ?? .current
        )
        return dates.map { PartnerEntry(date: $0, snapshot: snapshot, image: image) }
    }

    private func loadImage(for post: PostSummary?, from store: AppGroupStore?, displaySize: CGSize) -> UIImage? {
        guard
            let post, post.kind != .note,
            let fileName = post.thumbnailFileName,
            let url = store?.existingThumbnailURL(fileName: fileName)
        else { return nil }
        return ImageDownsampler.image(at: url, maxPixelSize: ImageDownsampler.maxPixelSize(for: displaySize))
    }
}

extension PartnerEntry {
    /// Gallery / redacted placeholder: a sample note from "Elif".
    static var placeholder: PartnerEntry {
        PartnerEntry(
            date: .now,
            snapshot: SampleData.pairedSnapshot(
                latestPartnerPost: SampleData.notePost(text: String(localized: "widget.placeholder.note"))
            ),
            image: nil
        )
    }
}
