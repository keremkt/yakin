import SwiftUI
import WidgetKit
import YakinKit
import YakinUI

/// Lock screen widgets (CLAUDE.md §7 Phase 1). They render in vibrant mode: monochrome,
/// so they rely on text and SF Symbols only, never on photos.

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

/// Snapshot-only provider (no images) shared by the lock screen widgets.
struct SnapshotTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: .now, snapshot: SampleData.pairedSnapshot())
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        let snapshot = WidgetDataSource.loadSnapshot(from: WidgetDataSource.makeStore())
        completion(SnapshotEntry(date: .now, snapshot: context.isPreview && snapshot?.pairing != .paired ? SampleData.pairedSnapshot() : snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let snapshot = WidgetDataSource.loadSnapshot(from: WidgetDataSource.makeStore())
        let dates = WidgetRefreshSchedule.entryDates(
            now: .now,
            postDate: snapshot?.latestPartnerPost?.createdAt,
            timeZone: snapshot?.timeZone ?? .current
        )
        completion(Timeline(entries: dates.map { SnapshotEntry(date: $0, snapshot: snapshot) }, policy: .atEnd))
    }
}

// MARK: - Rectangular: latest post

struct LockScreenPostWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.lockScreenPost, provider: SnapshotTimelineProvider()) { entry in
            LockScreenPostView(entry: entry)
        }
        .configurationDisplayName("widget.lockPost.name")
        .description("widget.lockPost.description")
        .supportedFamilies([.accessoryRectangular, .accessoryInline])
    }
}

struct LockScreenPostView: View {
    let entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .containerBackground(for: .widget) { Color.clear }
            .widgetURL(entry.snapshot?.latestPartnerPost.map { DeepLink.post($0.id) } ?? DeepLink.camera)
    }

    @ViewBuilder
    private var content: some View {
        if let snapshot = entry.snapshot, snapshot.pairing == .paired, let post = snapshot.latestPartnerPost {
            let name = snapshot.partner?.displayName ?? ""
            if family == .accessoryInline {
                Text(headline(post, name: name))
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    Text(headline(post, name: name))
                        .font(.headline)
                        .widgetAccentable()
                        .lineLimit(1)
                    if post.kind == .note, let text = post.caption {
                        Text(verbatim: text)
                            .font(.system(.body, design: .serif).italic())
                            .lineLimit(2)
                    } else if let caption = post.caption, !caption.isEmpty {
                        Text(verbatim: caption).lineLimit(1)
                    }
                    Text(entry.date.timeIntervalSince(post.createdAt) < 60 ? String(localized: "time.justNow") : relative(post.createdAt))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            switch entry.snapshot?.pairing {
            case .waitingForPartner?:
                Label("widget.lock.waiting", systemImage: "hourglass")
            case .paired?:
                Label("widget.lock.noPosts", systemImage: "heart")
            default:
                Label("widget.lock.unpaired", systemImage: "heart")
            }
        }
    }

    /// "📷 Elif yeni bir fotoğraf gönderdi" / "📝 Elif bir not bıraktı" / "✏️ Elif bir çizim gönderdi".
    private func headline(_ post: PostSummary, name: String) -> LocalizedStringKey {
        switch post.kind {
        case .photo: "widget.lock.photo \(name)"
        case .note: "widget.lock.note \(name)"
        case .doodle: "widget.lock.doodle \(name)"
        }
    }

    private func relative(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: entry.date)
    }
}

// MARK: - Circular: days together

struct LockScreenDaysWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.lockScreenDays, provider: SnapshotTimelineProvider()) { entry in
            LockScreenDaysView(entry: entry)
        }
        .configurationDisplayName("widget.lockDays.name")
        .description("widget.lockDays.description")
        .supportedFamilies([.accessoryCircular])
    }
}

struct LockScreenDaysView: View {
    let entry: SnapshotEntry

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            if let days = entry.snapshot?.daysTogether(at: entry.date) {
                VStack(spacing: -2) {
                    Image(systemName: "heart.fill")
                        .font(.caption2)
                        .widgetAccentable()
                    Text(days, format: .number)
                        .font(.system(.title3, design: .rounded, weight: .bold).monospacedDigit())
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Text(days == 1 ? LocalizedStringKey("widget.lockDays.unit.one") : LocalizedStringKey("widget.lockDays.unit.other"))
                        .font(.system(size: 9, weight: .semibold))
                        .textCase(.uppercase)
                }
                .padding(4)
            } else {
                Image(systemName: "heart")
                    .font(.title3)
            }
        }
        .containerBackground(for: .widget) { Color.clear }
        .widgetURL(DeepLink.camera)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.snapshot?.daysTogether(at: entry.date).map { Text("widget.daysTogether \($0)") } ?? Text("widget.lock.unpaired"))
    }
}

// MARK: - Previews

#Preview("Rectangular", as: .accessoryRectangular) {
    LockScreenPostWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: SampleData.pairedSnapshot())
    SnapshotEntry(date: .now, snapshot: SampleData.pairedSnapshot(latestPartnerPost: SampleData.photoPost()))
    SnapshotEntry(date: .now, snapshot: SampleData.waitingSnapshot)
    SnapshotEntry(date: .now, snapshot: nil)
}

#Preview("Circular", as: .accessoryCircular) {
    LockScreenDaysWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: SampleData.pairedSnapshot())
    SnapshotEntry(date: .now, snapshot: nil)
}
