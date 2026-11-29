import SwiftUI
import UIKit
import UserNotifications
import YakinFeatures
import YakinKit
import YakinUI

/// Demo builds only: makes the in-memory partner send a note or photo after 5 seconds, so the
/// tester can go to the Home Screen and watch the widget update. A local notification stands in
/// for the push (push needs a paid developer account).
struct DemoPartnerPanel: View {
    @Environment(SessionModel.self) private var session
    @State private var isScheduled = false

    static let delay: Duration = .seconds(5)

    var body: some View {
        Card(raised: true) {
            VStack(alignment: .leading, spacing: YakinSpacing.s) {
                Label("demo.partner.title", systemImage: "wand.and.stars")
                    .font(YakinFont.headline)
                    .foregroundStyle(YakinColor.textPrimary)
                Text(isScheduled ? LocalizedStringKey("demo.partner.scheduled") : LocalizedStringKey("demo.partner.hint"))
                    .font(YakinFont.footnote)
                    .foregroundStyle(YakinColor.textSecondary)
                HStack(spacing: YakinSpacing.s) {
                    Button("demo.partner.note", systemImage: "note.text") { schedule(.note) }
                    Button("demo.partner.photo", systemImage: "photo") { schedule(.photo) }
                }
                .buttonStyle(.yakinSecondary)
                .disabled(isScheduled)
            }
        }
    }

    private func schedule(_ kind: PostKind) {
        guard let backend = session.backend as? InMemoryBackend else { return }
        let partnerName = session.partner?.displayName ?? "Elif"
        let notes = [
            String(localized: "demo.partner.note1"),
            String(localized: "demo.partner.note2"),
            String(localized: "demo.partner.note3"),
        ]
        let noteText = notes.randomElement()!
        isScheduled = true
        postLocalNotification(title: partnerName, body: kind == .note ? noteText : String(localized: "push.post.photo"))

        // Keep running for a few seconds after the user leaves the app.
        let taskID = UIApplication.shared.beginBackgroundTask(withName: "demo-partner-post")
        Task {
            try? await Task.sleep(for: Self.delay)
            let image = kind == .photo ? DemoPhoto.jpeg() : nil
            await backend.simulatePartnerPost(
                kind: kind,
                caption: kind == .note ? noteText : nil,
                noteStyle: NoteStyle.allCases.randomElement() ?? .peach,
                image: image
            )
            await session.refresh()
            isScheduled = false
            UIApplication.shared.endBackgroundTask(taskID)
        }
    }

    private func postLocalNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let seconds = TimeInterval(Self.delay.components.seconds)
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        )
        UNUserNotificationCenter.current().add(request)
    }
}

/// A stand-in "photo" from the partner: warm gradient, emoji and the time.
private enum DemoPhoto {
    @MainActor
    static func jpeg() -> Data? {
        let renderer = ImageRenderer(content: DemoPhotoArt(date: .now, emoji: ["☕️", "🌅", "🌙", "🍕", "📚", "🌸"].randomElement()!))
        renderer.scale = 1
        renderer.proposedSize = ProposedViewSize(width: 900, height: 900)
        return renderer.uiImage?.jpegData(compressionQuality: 0.8)
    }
}

private struct DemoPhotoArt: View {
    let date: Date
    let emoji: String

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0xFFB38A), Color(hex: 0xE5484D), Color(hex: 0x3A1F2B)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Text(verbatim: emoji).font(.system(size: 260))
            Text(date, format: .dateTime.hour().minute().second())
                .font(.system(size: 56, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white.opacity(0.9))
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 60)
        }
        .frame(width: 900, height: 900)
    }
}

#Preview {
    let environment = AppEnvironment.preview(.paired)
    DemoPartnerPanel()
        .padding()
        .environment(environment.session)
        .task { await environment.session.refresh() }
}
