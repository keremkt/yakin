import SwiftUI
import YakinFeatures
import YakinUI

/// Step 3: the name the partner sees ("Elif'in ekranına gönderildi").
struct NameStepView: View {
    @Environment(SessionModel.self) private var session
    @AppStorage("onboarding.appleGivenName") private var appleGivenName = ""
    @State private var name = ""
    @FocusState private var focused: Bool

    private var isValid: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return (1...40).contains(trimmed.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: YakinSpacing.l) {
            StepHeader("onboarding.name.title", subtitle: "onboarding.name.subtitle")
            TextField("onboarding.name.placeholder", text: $name)
                .font(YakinFont.title2)
                .textContentType(.givenName)
                .submitLabel(.continue)
                .focused($focused)
                .padding(YakinSpacing.m)
                .background(YakinColor.surface, in: .rect(cornerRadius: YakinRadius.small, style: .continuous))
                .onSubmit(save)
            Spacer()
            PrimaryButton("common.continue", isLoading: session.isWorking, action: save)
                .disabled(!isValid)
        }
        .padding(YakinSpacing.l)
        .yakinScreen()
        .onAppear {
            if name.isEmpty { name = appleGivenName }
            focused = true
        }
    }

    private func save() {
        guard isValid else { return }
        Task { await session.createProfile(name: name) }
    }
}

#Preview {
    let environment = AppEnvironment.preview(.needsProfile)
    NameStepView().environment(environment.session)
}
