import Foundation
import Observation
import SwiftUI
import WidgetKit
import YakinKit
import YakinUI
import os

/// Phase 0 demo: writes sample data to the App Group and reloads the widget,
/// proving the app → App Group → widget path works before any backend exists.
@MainActor
@Observable
final class WidgetDemoModel {
    private(set) var snapshot: WidgetSnapshot?
    private(set) var installedWidgets: [String] = []
    private(set) var errorMessage: String?
    /// Increments after each successful write; drives `.sensoryFeedback`.
    private(set) var writeCount = 0

    private let store: AppGroupStore?
    private let logger = Logger(subsystem: "app.yakin", category: "widget-demo")

    init(store: AppGroupStore?) {
        self.store = store
    }

    func refresh() async {
        snapshot = try? store?.loadSnapshot()
        installedWidgets = await Self.currentWidgetDescriptions()
    }

    func writeNote(text: String, style: NoteStyle) {
        write(SampleData.pairedSnapshot(latestPartnerPost: SampleData.notePost(text: text, style: style, createdAt: .now)))
    }

    func writePhoto(caption: String) {
        guard let store else { return fail(AppGroupStore.StoreError.appGroupUnavailable("-")) }
        guard let jpeg = Self.renderSamplePhoto() else { return }
        do {
            let postID = UUID()
            let fileName = try store.saveThumbnail(jpeg, postID: postID)
            let post = PostSummary(
                id: postID,
                senderID: SampleData.partnerID,
                kind: .photo,
                caption: caption,
                thumbnailFileName: fileName,
                createdAt: .now
            )
            write(SampleData.pairedSnapshot(latestPartnerPost: post))
        } catch {
            fail(error)
        }
    }

    func writePairedWithoutPosts() {
        write(SampleData.pairedSnapshot(latestPartnerPost: nil))
    }

    func writeWaitingForPartner() {
        write(SampleData.waitingSnapshot)
    }

    func clear() {
        guard let store else { return fail(AppGroupStore.StoreError.appGroupUnavailable("-")) }
        do {
            try store.removeAll()
            didWrite(nil)
        } catch {
            fail(error)
        }
    }

    // MARK: - Private

    private func write(_ snapshot: WidgetSnapshot) {
        guard let store else { return fail(AppGroupStore.StoreError.appGroupUnavailable("-")) }
        do {
            try store.saveSnapshot(snapshot)
            didWrite(snapshot)
        } catch {
            fail(error)
        }
    }

    private func didWrite(_ snapshot: WidgetSnapshot?) {
        self.snapshot = snapshot
        errorMessage = nil
        writeCount += 1
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.partner)
    }

    private func fail(_ error: any Error) {
        logger.error("Demo write failed: \(String(describing: error), privacy: .public)")
        errorMessage = String(describing: error)
    }

    // nonisolated: the completion handler may run off the main thread.
    nonisolated private static func currentWidgetDescriptions() async -> [String] {
        await withCheckedContinuation { continuation in
            WidgetCenter.shared.getCurrentConfigurations { result in
                let descriptions = (try? result.get())?.map { "\($0.kind) · \($0.family)" } ?? []
                continuation.resume(returning: descriptions)
            }
        }
    }

    /// Renders a stand-in "photo" (warm gradient, film-like grain, timestamp) as a widget-sized JPEG.
    private static func renderSamplePhoto() -> Data? {
        let renderer = ImageRenderer(content: SamplePhotoView(date: .now))
        renderer.scale = 1
        renderer.proposedSize = ProposedViewSize(width: 900, height: 900)
        return renderer.uiImage?.jpegData(compressionQuality: 0.8)
    }
}

/// The artwork behind the demo photo.
private struct SamplePhotoView: View {
    let date: Date

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0xFFB38A), Color(hex: 0xE5484D), Color(hex: 0x3A1F2B)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(Color(hex: 0xFFF1D6).opacity(0.85))
                .frame(width: 260, height: 260)
                .blur(radius: 30)
                .offset(x: 180, y: -200)
            Text(verbatim: "☕️")
                .font(.system(size: 220))
            Text(date, format: .dateTime.hour().minute().second())
                .font(.system(size: 56, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white.opacity(0.9))
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 60)
        }
        .frame(width: 900, height: 900)
    }
}
