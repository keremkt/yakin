import Foundation

/// Which part of the app to show, derived from the session and backend state.
public enum AppPhase: Equatable, Sendable {
    case loading
    case signedOut
    /// Signed in with Apple, no profile row yet (name step).
    case needsProfile(userID: UUID)
    /// Profile exists; no couple, or an invite is pending (waiting screen).
    case pairing(me: Profile, pendingCouple: Couple?)
    case paired(me: Profile, couple: Couple, partner: Profile)

    public static func derive(userID: UUID?, profile: Profile?, couple: Couple?, partner: Profile?) -> AppPhase {
        guard let userID else { return .signedOut }
        guard let profile else { return .needsProfile(userID: userID) }
        guard let couple, couple.status != .ended else { return .pairing(me: profile, pendingCouple: nil) }
        if couple.status == .active, let partner {
            return .paired(me: profile, couple: couple, partner: partner)
        }
        return .pairing(me: profile, pendingCouple: couple.status == .pending ? couple : nil)
    }
}
