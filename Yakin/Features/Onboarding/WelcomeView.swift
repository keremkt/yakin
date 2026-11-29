import AuthenticationServices
import SwiftUI
import YakinFeatures
import YakinKit
import YakinUI

/// Step 1–2: the promise, shown on a fake home screen, then Sign in with Apple.
struct WelcomeView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionModel.self) private var session
    @Environment(\.colorScheme) private var colorScheme
    @State private var nonce = AppleSignInNonce()
    @AppStorage("onboarding.appleGivenName") private var appleGivenName = ""

    var body: some View {
        VStack(spacing: YakinSpacing.l) {
            FakeHomeScreen()
                .frame(maxHeight: 420)
                .padding(.top, YakinSpacing.l)

            VStack(spacing: YakinSpacing.xs) {
                Text("app.name")
                    .font(YakinFont.largeTitle)
                    .foregroundStyle(YakinColor.textPrimary)
                Text("app.tagline")
                    .font(YakinFont.title2)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(YakinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, YakinSpacing.l)

            Spacer(minLength: 0)

            VStack(spacing: YakinSpacing.s) {
                if !environment.isDemo {
                SignInWithAppleButton(.continue) { request in
                    nonce = AppleSignInNonce()
                    request.requestedScopes = [.fullName]
                    request.nonce = nonce.sha256
                } onCompletion: { result in
                    handle(result)
                }
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .frame(height: 54)
                .clipShape(.capsule)
                .disabled(session.isWorking)
                }

                if environment.isDemo {
                    Button("welcome.demo") {
                        Task { await session.signIn(idToken: "demo", nonce: "demo") }
                    }
                    .buttonStyle(.yakinSecondary)
                    Text("welcome.demo.explainer")
                        .font(YakinFont.footnote)
                        .foregroundStyle(YakinColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, YakinSpacing.l)
            .padding(.bottom, YakinSpacing.l)
        }
        .yakinScreen()
    }

    private func handle(_ result: Result<ASAuthorization, any Error>) {
        guard
            case .success(let authorization) = result,
            let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
            let tokenData = credential.identityToken,
            let idToken = String(data: tokenData, encoding: .utf8)
        else {
            if case .failure(let error) = result, (error as? ASAuthorizationError)?.code == .canceled { return }
            session.errorKey = "welcome.signIn.failed"
            return
        }
        // Apple shares the name only on the very first sign-in; keep it for the name step.
        if let given = credential.fullName?.givenName, !given.isEmpty {
            appleGivenName = given
        }
        let rawNonce = nonce.raw
        Task { await session.signIn(idToken: idToken, nonce: rawNonce) }
    }
}

/// A phone home screen where a widget with the partner's note fades in (the "aha" in one look).
private struct FakeHomeScreen: View {
    @State private var showsWidget = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: 44, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color(hex: 0x3A1F2B), Color(hex: 0x8C3A45), Color(hex: 0xF7B267)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .aspectRatio(0.56, contentMode: .fit)
            .overlay(alignment: .top) {
                VStack(spacing: YakinSpacing.m) {
                    ZStack {
                        if showsWidget {
                            NoteCardView(text: String(localized: "welcome.sampleNote"), style: .butter, signature: "Elif")
                                .transition(.scale(scale: 0.85).combined(with: .opacity))
                        } else {
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .fill(.white.opacity(0.18))
                        }
                    }
                    .frame(height: 150)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 4), spacing: 14) {
                        ForEach(0..<12, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(.white.opacity(0.22))
                                .aspectRatio(1, contentMode: .fit)
                        }
                    }
                }
                .padding(YakinSpacing.m)
                .padding(.top, YakinSpacing.l)
            }
            .shadow(color: .black.opacity(0.2), radius: 24, y: 12)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("welcome.illustration"))
            .task {
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 900))
                withAnimation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.35)) { showsWidget = true }
            }
    }
}

#Preview {
    let environment = AppEnvironment.preview(.signedOut)
    WelcomeView().environment(environment).environment(environment.session)
}
