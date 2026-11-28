import Foundation
import Observation
import YakinKit

/// Invite, join with a code, and the relationship start date (CLAUDE.md §6.1 steps 4–5).
@MainActor
@Observable
public final class PairingModel {
    public private(set) var invite: Invite?
    public var codeInput = ""
    public private(set) var isWorking = false
    public var errorKey: String?

    private let session: SessionModel

    public init(session: SessionModel) {
        self.session = session
    }

    public var canSubmitCode: Bool { InviteCode.isValid(codeInput) && !isWorking }

    /// Creates the invite (or returns the existing valid one).
    public func loadInvite() async {
        guard invite == nil || (invite?.expiresAt ?? .distantPast) < .now else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            invite = try await session.backend.createInvite()
            errorKey = nil
            await session.refresh() // the pending couple now exists
        } catch let error as PairingError {
            errorKey = error.localizationKey
        } catch {
            errorKey = "error.network"
        }
    }

    /// Fills the code field from pasted text (PasteButton).
    public func paste(_ text: String) {
        if let code = InviteCode.extract(from: text) {
            codeInput = InviteCode.formatted(code)
        }
    }

    /// Joins the partner's invite. Returns true on success.
    @discardableResult
    public func submitCode() async -> Bool {
        guard InviteCode.isValid(codeInput) else {
            errorKey = PairingError.inviteNotFound.localizationKey
            return false
        }
        isWorking = true
        defer { isWorking = false }
        do {
            switch try await session.backend.acceptInvite(code: codeInput) {
            case .success:
                errorKey = nil
                invite = nil
                await session.refresh()
                return true
            case .failure(let error):
                errorKey = error.localizationKey
                return false
            }
        } catch {
            errorKey = "error.network"
            return false
        }
    }

    /// Saves the start date and the device time zone as the couple's shared day boundary.
    public func setRelationshipStart(_ date: LocalDate, timeZone: TimeZone = .current) async {
        guard let couple = session.couple else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await session.backend.setRelationshipStart(date, coupleID: couple.id)
            if couple.timeZoneIdentifier != timeZone.identifier {
                try await session.backend.setTimeZone(timeZone.identifier, coupleID: couple.id)
            }
            errorKey = nil
            await session.refresh()
        } catch {
            errorKey = "error.network"
        }
    }

    /// Live counter for the date picker, before saving.
    public static func daysTogether(since date: Date, now: Date = .now, timeZone: TimeZone = .current) -> Int {
        DayCounter.daysTogether(since: LocalDate(date, in: timeZone), at: now, in: timeZone)
    }

    /// Polls while the waiting screen is visible, until the partner joins.
    public func waitForPartner(every interval: Duration = .seconds(5)) async {
        while !Task.isCancelled {
            if case .paired = session.phase { return }
            try? await Task.sleep(for: interval)
            if Task.isCancelled { return }
            await session.refresh()
        }
    }
}
