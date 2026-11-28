import Foundation
import Observation
import YakinKit

/// Source of truth for who is signed in, the couple and the partner. Every screen reads
/// `phase`; after each refresh the widget snapshot is rewritten so the widget matches the app.
@MainActor
@Observable
public final class SessionModel {
    public private(set) var phase: AppPhase = .loading
    public private(set) var latestPartnerPost: Post?
    /// String catalog key of the last error, for an alert.
    public var errorKey: String?
    public private(set) var isWorking = false

    public let backend: any BackendClient
    private let widgets: any WidgetSyncing

    public init(backend: any BackendClient, widgets: any WidgetSyncing) {
        self.backend = backend
        self.widgets = widgets
    }

    // MARK: Derived state

    public var me: Profile? {
        switch phase {
        case .pairing(let me, _), .paired(let me, _, _): me
        default: nil
        }
    }

    public var couple: Couple? {
        switch phase {
        case .paired(_, let couple, _): couple
        case .pairing(_, let pending): pending
        default: nil
        }
    }

    public var partner: Profile? {
        if case .paired(_, _, let partner) = phase { return partner }
        return nil
    }

    // MARK: Loading

    /// Reloads everything from the backend and syncs the widget.
    public func refresh() async {
        do {
            guard let userID = await backend.currentUserID() else {
                phase = .signedOut
                return
            }
            let profile = try await backend.fetchProfile(id: userID)
            let couple = profile == nil ? nil : try await backend.fetchOpenCouple()
            var partner: Profile?
            var latest: Post?
            if let couple, couple.status == .active, let partnerID = couple.partnerID(of: userID) {
                partner = try await backend.fetchProfile(id: partnerID)
                latest = try await backend.latestPost(from: partnerID, coupleID: couple.id)
            }
            latestPartnerPost = latest
            phase = AppPhase.derive(userID: userID, profile: profile, couple: couple, partner: partner)
            await syncWidget(me: profile, couple: couple, partner: partner, latest: latest)
        } catch {
            errorKey = "error.network"
            if phase == .loading { phase = .signedOut }
        }
    }

    private func syncWidget(me: Profile?, couple: Couple?, partner: Profile?, latest: Post?) async {
        let fresh = SnapshotReducer.snapshot(me: me, couple: couple, partner: partner, latestPartnerPost: latest?.summary())
        var merged = SnapshotReducer.merging(fresh: fresh, onDisk: widgets.loadSnapshot())

        // Download the thumbnail if the notification extension did not (e.g. push missed).
        if let post = latest, post.kind != .note, let path = post.thumbPath,
           merged.latestPartnerPost?.id == post.id, merged.latestPartnerPost?.thumbnailFileName == nil,
           let data = try? await backend.downloadImage(path: path),
           let fileName = widgets.saveThumbnail(data, postID: post.id) {
            merged.latestPartnerPost?.thumbnailFileName = fileName
        }

        if !merged.hasSameContent(as: widgets.loadSnapshot()) {
            widgets.save(merged)
            widgets.reloadWidgets()
        }
    }

    // MARK: Actions

    public func signIn(idToken: String, nonce: String) async {
        await perform {
            _ = try await self.backend.signInWithApple(idToken: idToken, nonce: nonce)
        }
    }

    public func createProfile(name: String) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...40).contains(trimmed.count), case .needsProfile(let userID) = phase else {
            errorKey = "onboarding.name.invalid"
            return
        }
        let locale = Locale.current.language.languageCode?.identifier == "en" ? "en" : "tr"
        await perform {
            try await self.backend.createProfile(Profile(id: userID, displayName: trimmed, locale: locale))
        }
    }

    public func signOut() async {
        await perform(refreshAfter: false) {
            try await self.backend.signOut()
        }
        widgets.removeAll()
        widgets.reloadWidgets()
        latestPartnerPost = nil
        phase = .signedOut
    }

    /// The couple ended on this phone (settings) or the other one (silent push).
    public func didEndCouple() async {
        widgets.resetForUnpairing(me: me?.member)
        widgets.reloadWidgets()
        latestPartnerPost = nil
        await refresh()
    }

    public func deleteAccount() async -> Bool {
        var succeeded = false
        await perform(refreshAfter: false) {
            try await self.backend.deleteAccount()
            succeeded = true
        }
        guard succeeded else { return false }
        widgets.removeAll()
        widgets.reloadWidgets()
        latestPartnerPost = nil
        phase = .signedOut
        return true
    }

    /// A push arrived while the app runs.
    public func handle(_ push: PushPayload) async {
        if case .coupleEnded = push {
            await didEndCouple()
        } else {
            await refresh()
        }
    }

    /// Runs `body`, maps errors to `errorKey`, then refreshes.
    func perform(refreshAfter: Bool = true, _ body: @MainActor () async throws -> Void) async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await body()
            errorKey = nil
        } catch let error as PairingError {
            errorKey = error.localizationKey
        } catch {
            errorKey = "error.generic"
        }
        if refreshAfter { await refresh() }
    }
}
