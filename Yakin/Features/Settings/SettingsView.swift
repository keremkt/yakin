import Photos
import SwiftUI
import UIKit
import YakinFeatures
import YakinKit
import YakinUI

/// Ayarlar: profile, notification preview, memories export, ending the pairing, account
/// (CLAUDE.md §6.4 and §9: in-app account deletion, data export).
struct SettingsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionModel.self) private var session
    @State private var model: SettingsModel?
    @State private var name = ""
    @State private var confirmEndStep = 0
    @State private var confirmsDelete = false
    @State private var confirmsSignOut = false
    @State private var exportProgress: (done: Int, total: Int)?
    @State private var exportMessageKey: String?
    @State private var showsWidgetGuide = false

    var body: some View {
        Form {
            Section("settings.profile") {
                TextField("onboarding.name.placeholder", text: $name)
                    .onSubmit { Task { await model?.updateName(name) } }
                    .submitLabel(.done)
            }

            Section {
                Toggle("settings.notifications.preview", isOn: Binding(
                    get: { model?.notificationPreview ?? true },
                    set: { value in Task { await model?.setNotificationPreview(value) } }
                ))
                Button("settings.notifications.system") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) }
                }
            } header: {
                Text("settings.notifications")
            } footer: {
                Text("settings.notifications.preview.footer")
            }

            Section("settings.widget") {
                Button("settings.widget.guide") { showsWidgetGuide = true }
            }

            Section {
                Button {
                    Task { await exportMemories() }
                } label: {
                    if let progress = exportProgress {
                        Label("settings.memories.exporting \(progress.done) \(progress.total)", systemImage: "arrow.down.circle")
                    } else {
                        Label("settings.memories.export", systemImage: "square.and.arrow.down")
                    }
                }
                .disabled(exportProgress != nil)
            } header: {
                Text("settings.memories")
            } footer: {
                Text("settings.memories.footer")
            }

            Section {
                Button("settings.endCouple", role: .destructive) { confirmEndStep = 1 }
            } footer: {
                Text("settings.endCouple.footer")
            }

            Section("settings.account") {
                Button("settings.signOut") { confirmsSignOut = true }
                Button("settings.deleteAccount", role: .destructive) { confirmsDelete = true }
            }

            Section {
                LabeledContent("settings.version", value: environment.appVersion ?? "-")
                if environment.isDemo {
                    Text("settings.demoMode").foregroundStyle(YakinColor.textSecondary)
                }
                #if DEBUG
                NavigationLink("root.widgetDemo") { WidgetDemoView() }
                NavigationLink("root.designSystem") { DesignSystemGalleryView() }
                #endif
            }
        }
        .navigationTitle("settings.title")
        .scrollContentBackground(.hidden)
        .background(YakinColor.bg)
        .disabled(model?.isWorking ?? false)
        .onAppear {
            if model == nil { model = SettingsModel(session: session) }
            name = session.me?.displayName ?? ""
        }
        // Ending the pairing asks twice (CLAUDE.md §6.4), offering the export in between.
        .confirmationDialog("settings.endCouple.confirm1.title", isPresented: Binding(get: { confirmEndStep == 1 }, set: { if !$0 && confirmEndStep == 1 { confirmEndStep = 0 } }), titleVisibility: .visible) {
            Button("settings.memories.export") {
                confirmEndStep = 0
                Task { await exportMemories() }
            }
            Button("settings.endCouple.continue", role: .destructive) { confirmEndStep = 2 }
            Button("common.cancel", role: .cancel) { confirmEndStep = 0 }
        } message: {
            Text("settings.endCouple.confirm1.message")
        }
        .alert("settings.endCouple.confirm2.title", isPresented: Binding(get: { confirmEndStep == 2 }, set: { if !$0 { confirmEndStep = 0 } })) {
            Button("settings.endCouple", role: .destructive) {
                Task { _ = await model?.endCouple() }
            }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("settings.endCouple.confirm2.message \(session.partner?.displayName ?? "")")
        }
        .alert("settings.deleteAccount.confirm.title", isPresented: $confirmsDelete) {
            Button("settings.deleteAccount", role: .destructive) {
                Task {
                    if await model?.deleteAccount() == true { OnboardingProgressStore.reset() }
                }
            }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("settings.deleteAccount.confirm.message")
        }
        .alert("settings.signOut.confirm", isPresented: $confirmsSignOut) {
            Button("settings.signOut", role: .destructive) {
                Task {
                    await session.signOut()
                    environment.registrar.forget()
                    OnboardingProgressStore.reset()
                }
            }
            Button("common.cancel", role: .cancel) {}
        }
        .alert(Text(LocalizedStringKey(exportMessageKey ?? "")), isPresented: Binding(get: { exportMessageKey != nil }, set: { if !$0 { exportMessageKey = nil } })) {
            Button("common.ok") { exportMessageKey = nil }
        }
        .errorAlert(Binding(get: { model?.errorKey }, set: { model?.errorKey = $0 }))
        .sheet(isPresented: $showsWidgetGuide) {
            WidgetGuideView(onFinish: { showsWidgetGuide = false })
        }
    }

    /// "Anıları indir": saves every photo to the photo library (add-only permission).
    private func exportMemories() async {
        guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else {
            exportMessageKey = "settings.memories.noPermission"
            return
        }
        exportProgress = (0, 0)
        defer { exportProgress = nil }
        do {
            let images = try await MemoriesModel(session: session).downloadAllImages { done, total in
                exportProgress = (done, total)
            }
            for data in images {
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
                }
            }
            exportMessageKey = images.isEmpty ? "settings.memories.nothing" : "settings.memories.saved"
        } catch {
            exportMessageKey = "settings.memories.failed"
        }
    }
}

#Preview {
    let environment = AppEnvironment.preview(.paired)
    NavigationStack { SettingsView() }
        .environment(environment)
        .environment(environment.session)
        .task { await environment.session.refresh() }
}
