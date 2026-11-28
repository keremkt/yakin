import Foundation

/// Invite codes: 6 symbols from an alphabet without look-alikes (no I, O, 0, 1).
/// Mirrors the check constraint on `invites.code`.
public enum InviteCode {
    public static let alphabet = Set("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
    public static let length = 6

    /// Uppercases and drops spaces, dashes and other separators, so "abc-234" and "ABC 234" work.
    public static func normalize(_ input: String) -> String {
        String(input.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) })
    }

    public static func isValid(_ input: String) -> Bool {
        let code = normalize(input)
        return code.count == length && code.allSatisfy(alphabet.contains)
    }

    /// "ABC234" → "ABC 234" for display and sharing.
    public static func formatted(_ code: String) -> String {
        let normalized = normalize(code)
        guard normalized.count == length else { return normalized }
        return "\(normalized.prefix(3)) \(normalized.suffix(3))"
    }

    /// Extracts a code from pasted text such as an invite message.
    public static func extract(from text: String) -> String? {
        // Prefer a standalone 6-symbol token ("Kodum: ABC234"), then a "ABC 234" pair.
        let tokens = text.uppercased().split(whereSeparator: { !($0.isASCII && ($0.isLetter || $0.isNumber)) }).map(String.init)
        if let token = tokens.first(where: { $0.count == length && $0.allSatisfy(alphabet.contains) }) {
            return token
        }
        for (first, second) in zip(tokens, tokens.dropFirst()) where first.count == 3 && second.count == 3 {
            let joined = first + second
            if joined.allSatisfy(alphabet.contains) { return joined }
        }
        return nil
    }
}

/// Business errors returned by `accept_invite` (see supabase/migrations/*_pairing_rpcs.sql).
public enum PairingError: Error, Equatable, Sendable {
    case notAuthenticated
    case profileMissing
    case alreadyPaired
    case rateLimited
    case inviteNotFound
    case inviteUsed
    case inviteExpired
    case ownInvite
    case inviterUnavailable
    case unknown(String)

    public init(code: String) {
        switch code {
        case "not_authenticated": self = .notAuthenticated
        case "profile_missing": self = .profileMissing
        case "already_paired": self = .alreadyPaired
        case "rate_limited": self = .rateLimited
        case "invite_not_found": self = .inviteNotFound
        case "invite_used": self = .inviteUsed
        case "invite_expired": self = .inviteExpired
        case "own_invite": self = .ownInvite
        case "inviter_unavailable": self = .inviterUnavailable
        default: self = .unknown(code)
        }
    }

    /// String catalog key for the user-facing message.
    public var localizationKey: String {
        switch self {
        case .notAuthenticated: "pairing.error.notAuthenticated"
        case .profileMissing: "pairing.error.profileMissing"
        case .alreadyPaired: "pairing.error.alreadyPaired"
        case .rateLimited: "pairing.error.rateLimited"
        case .inviteNotFound: "pairing.error.notFound"
        case .inviteUsed: "pairing.error.used"
        case .inviteExpired: "pairing.error.expired"
        case .ownInvite: "pairing.error.own"
        case .inviterUnavailable: "pairing.error.inviterUnavailable"
        case .unknown: "pairing.error.unknown"
        }
    }
}

/// `accept_invite` returns `{"couple_id": …}` or `{"error": …}`.
public struct AcceptInviteResponse: Decodable, Sendable {
    public var coupleID: UUID?
    public var error: String?

    enum CodingKeys: String, CodingKey {
        case coupleID = "couple_id"
        case error
    }

    public func result() -> Result<UUID, PairingError> {
        if let coupleID { return .success(coupleID) }
        return .failure(PairingError(code: error ?? "unknown"))
    }
}
