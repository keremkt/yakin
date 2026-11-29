import SwiftUI
import YakinFeatures
import YakinKit
import YakinUI

/// Step 4: big "Davet gönder", smaller "Kodum var" (CLAUDE.md §6.1).
struct PairView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionModel.self) private var session
    @State private var pairing: PairingModel?
    @State private var showsCodeEntry = false

    var body: some View {
        VStack(alignment: .leading, spacing: YakinSpacing.l) {
            StepHeader("pairing.title", subtitle: "pairing.subtitle")

            if let invite = pairing?.invite {
                InviteCodeCard(code: invite.code)
            }

            Spacer()

            if let pairing, let invite = pairing.invite {
                InviteShareButton(code: invite.code, partnerHint: nil)
            } else {
                PrimaryButton("pairing.invite", systemImage: "paperplane.fill", isLoading: true) {}
            }
            Button("pairing.haveCode") { showsCodeEntry = true }
                .buttonStyle(.yakinSecondary)
        }
        .padding(YakinSpacing.l)
        .yakinScreen()
        .task {
            let model = pairing ?? PairingModel(session: session)
            pairing = model
            // Creating the invite up front makes "Davet gönder" a single tap.
            await model.loadInvite()
        }
        .sheet(isPresented: $showsCodeEntry) {
            if let pairing {
                CodeEntryView(pairing: pairing)
                    .presentationDetents([.medium])
            }
        }
        .errorAlert(Binding(get: { pairing?.errorKey }, set: { pairing?.errorKey = $0 }))
    }
}

/// The code, large and spaced, so it can also be read out over the phone.
struct InviteCodeCard: View {
    let code: String

    var body: some View {
        Card(raised: true) {
            VStack(alignment: .leading, spacing: YakinSpacing.xxs) {
                Text("pairing.yourCode")
                    .font(YakinFont.footnote)
                    .foregroundStyle(YakinColor.textSecondary)
                Text(verbatim: InviteCode.formatted(code))
                    .font(YakinFont.counter(.largeTitle))
                    .tracking(4)
                    .foregroundStyle(YakinColor.textPrimary)
                    .textSelection(.enabled)
                    .accessibilityLabel(Text(verbatim: code.map(String.init).joined(separator: " ")))
            }
        }
    }
}

/// Share sheet with a ready message: WhatsApp, iMessage… (CLAUDE.md §2 invite loop).
struct InviteShareButton: View {
    @Environment(AppEnvironment.self) private var environment
    let code: String
    let partnerHint: String?

    private var message: String {
        let formatted = InviteCode.formatted(code)
        if let link = environment.configuration?.appStoreURL {
            return String(localized: "pairing.share.messageWithLink \(formatted) \(link.absoluteString)")
        }
        return String(localized: "pairing.share.message \(formatted)")
    }

    var body: some View {
        ShareLink(item: message) {
            Label("pairing.invite", systemImage: "paperplane.fill")
        }
        .buttonStyle(.yakinPrimary)
    }
}

/// "Kodum var": paste or type the partner's code.
struct CodeEntryView: View {
    @Bindable var pairing: PairingModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: YakinSpacing.m) {
            StepHeader("pairing.code.title", subtitle: "pairing.code.subtitle")
            HStack(spacing: YakinSpacing.s) {
                TextField("pairing.code.placeholder", text: $pairing.codeInput)
                    .font(YakinFont.counter(.title2))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .focused($focused)
                    .submitLabel(.join)
                    .onSubmit(submit)
                    .padding(YakinSpacing.m)
                    .background(YakinColor.surface, in: .rect(cornerRadius: YakinRadius.small, style: .continuous))
                // PasteButton reads the clipboard without the permission prompt.
                PasteButton(payloadType: String.self) { strings in
                    let text = strings.first ?? ""
                    Task { @MainActor in pairing.paste(text) }
                }
                .labelStyle(.iconOnly)
                .buttonBorderShape(.capsule)
            }
            if let errorKey = pairing.errorKey {
                Text(LocalizedStringKey(errorKey))
                    .font(YakinFont.footnote)
                    .foregroundStyle(YakinColor.accent)
            }
            Spacer()
            PrimaryButton("pairing.code.join", isLoading: pairing.isWorking, action: submit)
                .disabled(!pairing.canSubmitCode)
        }
        .padding(YakinSpacing.l)
        .yakinScreen()
        .onAppear { focused = true }
    }

    private func submit() {
        Task {
            if await pairing.submitCode() { dismiss() }
        }
    }
}

#Preview {
    let environment = AppEnvironment.preview(.waiting)
    PairView().environment(environment).environment(environment.session)
}
