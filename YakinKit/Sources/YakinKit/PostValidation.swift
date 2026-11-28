import Foundation

/// Client-side mirror of the `posts` check constraints, so the UI can stop input before the
/// server rejects it. Lengths count Unicode scalars, like Postgres `char_length`.
public enum PostLimits {
    public static let photoCaption = 40
    public static let noteText = 280

    public static func length(_ text: String) -> Int {
        text.unicodeScalars.count
    }

    /// Trims a caption to the limit without splitting a character.
    public static func clamp(_ text: String, to limit: Int) -> String {
        var result = ""
        var count = 0
        for character in text {
            let scalars = character.unicodeScalars.count
            if count + scalars > limit { break }
            result.append(character)
            count += scalars
        }
        return result
    }
}

public enum PostDraftError: Error, Equatable, Sendable {
    case emptyNote
    case noteTooLong
    case captionTooLong
}

public enum PostDraft: Sendable, Equatable {
    case photo(caption: String?)
    case note(text: String, style: NoteStyle)

    /// The caption or note text as it will be stored (trimmed; empty captions become nil).
    public func validated() throws(PostDraftError) -> (caption: String?, noteStyle: NoteStyle?) {
        switch self {
        case .photo(let caption):
            let trimmed = caption?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard PostLimits.length(trimmed) <= PostLimits.photoCaption else { throw .captionTooLong }
            return (trimmed.isEmpty ? nil : trimmed, nil)
        case .note(let text, let style):
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { throw .emptyNote }
            guard PostLimits.length(trimmed) <= PostLimits.noteText else { throw .noteTooLong }
            return (trimmed, style)
        }
    }
}
