import Foundation

/// "Elif'in", "Burak'ın", "Ayşe'nin" in Turkish; "Elif's" in English.
/// Used for "Elif'in ekranına gönderildi ✓" (CLAUDE.md §6.3).
public enum Possessive {
    public static func form(of name: String, languageCode: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return trimmed }
        guard languageCode == "tr" else {
            return trimmed.lowercased().hasSuffix("s") ? trimmed + "'" : trimmed + "'s"
        }
        return trimmed + "'" + turkishGenitiveSuffix(for: trimmed)
    }

    /// Vowel harmony: last vowel a/ı → ın, e/i → in, o/u → un, ö/ü → ün;
    /// a buffer "n" after a final vowel (Ayşe'nin, Su'nun).
    static func turkishGenitiveSuffix(for name: String) -> String {
        let lower = name.lowercased(with: Locale(identifier: "tr_TR"))
        let vowels: [Character: String] = [
            "a": "ın", "ı": "ın", "â": "ın",
            "e": "in", "i": "in", "î": "in",
            "o": "un", "u": "un", "û": "un",
            "ö": "ün", "ü": "ün",
        ]
        let lastVowelSuffix = lower.reversed().lazy.compactMap { vowels[$0] }.first ?? "in"
        let endsWithVowel = lower.last.map { vowels[$0] != nil } ?? false
        return (endsWithVowel ? "n" : "") + lastVowelSuffix
    }
}
