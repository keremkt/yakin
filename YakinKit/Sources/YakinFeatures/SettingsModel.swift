import Foundation
import Observation
import YakinKit

@MainActor
@Observable
public final class SettingsModel {
    public private(set) var isWorking = false
    public var errorKey: String?

    private let session: SessionModel

    public init(session: SessionModel) {
        self.session = session
    }

    public var notificationPreview: Bool { session.me?.notificationPreview ?? true }

    public func setNotificationPreview(_ enabled: Bool) async {
        guard let me = session.me else { return }
        await run { try await self.session.backend.setNotificationPreview(enabled, userID: me.id) }
        await session.refresh()
    }

    public func updateName(_ name: String) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let me = session.me, (1...40).contains(trimmed.count) else {
            errorKey = "onboarding.name.invalid"
            return
        }
        await run { try await self.session.backend.updateDisplayName(trimmed, userID: me.id) }
        await session.refresh()
    }

    /// Ends the pairing (or cancels a pending invite). Shared posts are deleted for both.
    public func endCouple() async -> Bool {
        let ok = await run { try await self.session.backend.endCouple() }
        if ok { await session.didEndCouple() }
        return ok
    }

    public func deleteAccount() async -> Bool {
        await session.deleteAccount()
    }

    @discardableResult
    private func run(_ body: @MainActor () async throws -> Void) async -> Bool {
        isWorking = true
        defer { isWorking = false }
        do {
            try await body()
            errorKey = nil
            return true
        } catch {
            errorKey = "error.generic"
            return false
        }
    }
}
