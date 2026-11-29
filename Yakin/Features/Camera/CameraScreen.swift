import PhotosUI
import SwiftUI
import UIKit
import YakinFeatures
import YakinKit
import YakinUI

/// The default tab: shoot or pick a photo, or write a note, and send in two taps.
struct CameraScreen: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionModel.self) private var session
    @State private var composer: ComposerModel?
    @State private var camera = CameraController()
    @State private var cameraAllowed = false
    @State private var capturedImage: CapturedImage?
    @State private var pickerItem: PhotosPickerItem?
    @State private var isCapturing = false

    struct CapturedImage: Equatable {
        var data: Data
        var preview: UIImage
    }

    var body: some View {
        VStack(spacing: YakinSpacing.m) {
            PartnerStrip()
                .padding(.horizontal, YakinSpacing.m)

            viewfinder
                .padding(.horizontal, YakinSpacing.s)

            controls
                .padding(.horizontal, YakinSpacing.m)
                .padding(.bottom, YakinSpacing.s)
        }
        .padding(.top, YakinSpacing.s)
        .yakinScreen()
        .overlay(alignment: .top) { sentToast }
        .task {
            if composer == nil {
                composer = ComposerModel(session: session, imageProcessor: environment.imageProcessor)
            }
            if CameraController.isAvailable {
                cameraAllowed = await CameraController.requestAccess()
            }
            if cameraAllowed { camera.start() }
        }
        .onDisappear { camera.stop() }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    capturedImage = CapturedImage(data: data, preview: image)
                }
                pickerItem = nil
            }
        }
        .sensoryFeedback(.success, trigger: composer?.sentCount ?? 0)
    }

    // MARK: Viewfinder

    @ViewBuilder
    private var viewfinder: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: YakinRadius.viewfinder, style: .continuous)
                .fill(Color.black)

            if composer?.mode == .note, let composer {
                NoteComposer(composer: composer)
            } else if let capturedImage {
                Image(uiImage: capturedImage.preview)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                if let composer { CaptionField(composer: composer).padding(YakinSpacing.m) }
            } else if cameraAllowed {
                CameraPreview(session: camera.session)
            } else {
                CameraUnavailableView()
            }
        }
        .clipShape(.rect(cornerRadius: YakinRadius.viewfinder, style: .continuous))
        .frame(maxHeight: .infinity)
    }

    // MARK: Controls

    @ViewBuilder
    private var controls: some View {
        if let composer {
            if capturedImage != nil && composer.mode == .photo {
                HStack(spacing: YakinSpacing.s) {
                    Button("camera.retake", systemImage: "arrow.counterclockwise") { capturedImage = nil }
                        .buttonStyle(.yakinSecondary)
                    PrimaryButton("camera.send", systemImage: "paperplane.fill", isLoading: composer.state == .sending) {
                        sendPhoto(composer)
                    }
                }
            } else if composer.mode == .note {
                VStack(spacing: YakinSpacing.s) {
                    ModePicker(composer: composer)
                    PrimaryButton("camera.send", systemImage: "paperplane.fill", isLoading: composer.state == .sending) {
                        Task { await composer.sendNote() }
                    }
                    .disabled(!composer.canSendNote)
                }
            } else {
                VStack(spacing: YakinSpacing.m) {
                    ModePicker(composer: composer)
                    HStack {
                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            Image(systemName: "photo.on.rectangle")
                                .font(.title2)
                                .frame(width: 56, height: 56)
                                .yakinGlass(in: .circle, interactive: true)
                        }
                        .accessibilityLabel(Text("camera.gallery"))
                        Spacer()
                        ShutterButton(isBusy: isCapturing) { capture() }
                            .disabled(!cameraAllowed)
                        Spacer()
                        Button { camera.flip() } label: {
                            Image(systemName: "arrow.triangle.2.circlepath.camera")
                                .font(.title2)
                                .frame(width: 56, height: 56)
                                .yakinGlass(in: .circle, interactive: true)
                        }
                        .disabled(!cameraAllowed)
                        .accessibilityLabel(Text("camera.flip"))
                    }
                    .foregroundStyle(YakinColor.textPrimary)
                }
            }
        }
    }

    @ViewBuilder
    private var sentToast: some View {
        if case .sent(let name)? = composer?.state {
            Label {
                Text("composer.sent \(Possessive.form(of: name, languageCode: environment.languageCode))")
            } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(YakinColor.success)
            }
            .font(YakinFont.callout.weight(.semibold))
            .padding(.horizontal, YakinSpacing.m)
            .padding(.vertical, YakinSpacing.s)
            .yakinGlass(in: .capsule)
            .padding(.top, YakinSpacing.s)
            .transition(.move(edge: .top).combined(with: .opacity))
            .task {
                try? await Task.sleep(for: .seconds(2.5))
                withAnimation { composer?.resetState() }
            }
        } else if case .failed(let key)? = composer?.state {
            Text(LocalizedStringKey(key))
                .font(YakinFont.callout)
                .padding(YakinSpacing.s)
                .yakinGlass(in: .capsule)
                .padding(.top, YakinSpacing.s)
                .onTapGesture { composer?.resetState() }
        }
    }

    private func capture() {
        guard !isCapturing else { return }
        isCapturing = true
        Task {
            defer { isCapturing = false }
            if let data = try? await camera.capture(), let image = UIImage(data: data) {
                withAnimation(.spring(duration: 0.3)) { capturedImage = CapturedImage(data: data, preview: image) }
            }
        }
    }

    private func sendPhoto(_ composer: ComposerModel) {
        guard let capturedImage else { return }
        Task {
            await composer.sendPhoto(capturedImage.data)
            if case .sent = composer.state {
                withAnimation(.spring(duration: 0.45, bounce: 0.3)) { self.capturedImage = nil }
            }
        }
    }
}

/// Foto / Not / Çizim (Çizim arrives in Phase 2).
private struct ModePicker: View {
    @Bindable var composer: ComposerModel

    var body: some View {
        GlassBar {
            modeButton(.photo, "camera.mode.photo")
            modeButton(.note, "camera.mode.note")
            Text("camera.mode.doodle")
                .font(YakinFont.callout)
                .foregroundStyle(YakinColor.textSecondary.opacity(0.6))
                .padding(.horizontal, YakinSpacing.s)
                .accessibilityHint(Text("camera.mode.doodle.soon"))
        }
    }

    private func modeButton(_ mode: ComposerModel.Mode, _ title: LocalizedStringKey) -> some View {
        Button {
            withAnimation(.spring(duration: 0.3)) { composer.mode = mode }
        } label: {
            Text(title)
                .font(YakinFont.callout.weight(composer.mode == mode ? .semibold : .regular))
                .foregroundStyle(composer.mode == mode ? YakinColor.accent : YakinColor.textPrimary)
                .padding(.horizontal, YakinSpacing.s)
                .padding(.vertical, YakinSpacing.xxs)
        }
        .accessibilityAddTraits(composer.mode == mode ? .isSelected : [])
    }
}

private struct ShutterButton: View {
    let isBusy: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().strokeBorder(YakinColor.textPrimary, lineWidth: 4).frame(width: 78, height: 78)
                Circle().fill(YakinColor.accent).frame(width: 64, height: 64).scaleEffect(isBusy ? 0.85 : 1)
            }
        }
        .animation(.spring(duration: 0.2), value: isBusy)
        .accessibilityLabel(Text("camera.shutter"))
    }
}

private struct CaptionField: View {
    @Bindable var composer: ComposerModel

    var body: some View {
        HStack {
            TextField("camera.caption.placeholder", text: $composer.caption)
                .font(YakinFont.callout)
                .foregroundStyle(.white)
            Text(composer.captionRemaining, format: .number)
                .font(YakinFont.counter(.caption))
                .foregroundStyle(.white.opacity(0.7))
        }
        .padding(.horizontal, YakinSpacing.m)
        .padding(.vertical, YakinSpacing.s)
        .background(.black.opacity(0.45), in: .capsule)
    }
}

private struct CameraUnavailableView: View {
    var body: some View {
        VStack(spacing: YakinSpacing.s) {
            Image(systemName: "camera.fill").font(.largeTitle)
            Text("camera.unavailable")
                .font(YakinFont.callout)
                .multilineTextAlignment(.center)
            Button("camera.openSettings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .font(YakinFont.callout.weight(.semibold))
        }
        .foregroundStyle(.white.opacity(0.85))
        .padding(YakinSpacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    let environment = AppEnvironment.preview(.paired)
    CameraScreen()
        .environment(environment)
        .environment(environment.session)
        .environment(environment.router)
        .task { await environment.session.refresh() }
}
