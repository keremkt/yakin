import CryptoKit
import Foundation

/// Nonce for Sign in with Apple: Apple receives the SHA-256 hash, Supabase the raw value,
/// and Supabase checks that they match (prevents replaying an ID token).
struct AppleSignInNonce {
    let raw: String

    init() {
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var generator = SystemRandomNumberGenerator()
        raw = String((0..<32).map { _ in charset.randomElement(using: &generator)! })
    }

    var sha256: String {
        SHA256.hash(data: Data(raw.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
