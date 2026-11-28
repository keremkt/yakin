import Foundation
import Observation
import YakinKit

/// Camera tab: photo with caption or a note on paper (CLAUDE.md §6.3).
@MainActor
@Observable
public final class ComposerModel {
    public enum Mode: String, CaseIterable, Sendable {
        case photo, note
    }

    public enum State: Equatable, Sendable {
        case idle
        case sending
        /// Shown as "Elif'in ekranına gönderildi ✓".
        case sent(partnerName: String)
        case failed(errorKey: String)
    }

    public var mode: Mode = .photo
    public var caption = "" {
        didSet {
            if PostLimits.length(caption) > PostLimits.photoCaption {
                caption = PostLimits.clamp(caption, to: PostLimits.photoCaption)
            }
        }
    }
    public var noteText = "" {
        didSet {
            if PostLimits.length(noteText) > PostLimits.noteText {
                noteText = PostLimits.clamp(noteText, to: PostLimits.noteText)
            }
        }
    }
    public var noteStyle: NoteStyle = .default
    public private(set) var state: State = .idle
    /// Increments on every successful send (drives `.sensoryFeedback(.success)`).
    public private(set) var sentCount = 0

    private let session: SessionModel
    private let imageProcessor: any ImageProcessing

    public init(session: SessionModel, imageProcessor: any ImageProcessing) {
        self.session = session
        self.imageProcessor = imageProcessor
    }

    public var captionRemaining: Int { PostLimits.photoCaption - PostLimits.length(caption) }
    public var noteRemaining: Int { PostLimits.noteText - PostLimits.length(noteText) }
    public var canSendNote: Bool {
        state != .sending && !noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public func sendPhoto(_ imageData: Data) async {
        await send(draft: .photo(caption: caption), image: imageData)
    }

    public func sendNote() async {
        await send(draft: .note(text: noteText, style: noteStyle), image: nil)
    }

    public func resetState() {
        if case .sending = state { return }
        state = .idle
    }

    private func send(draft: PostDraft, image: Data?) async {
        guard case .paired(_, let couple, let partner) = session.phase else {
            state = .failed(errorKey: "composer.error.notPaired")
            return
        }
        let fields: (caption: String?, noteStyle: NoteStyle?)
        do {
            fields = try draft.validated()
        } catch {
            state = .failed(errorKey: "composer.error.invalid")
            return
        }

        state = .sending
        let postID = UUID()
        do {
            var newPost = NewPost(id: postID, coupleID: couple.id, kind: image == nil ? .note : .photo, caption: fields.caption, noteStyle: fields.noteStyle)
            if let image {
                let prepared = try await imageProcessor.prepare(image)
                let fullPath = StoragePath.fullImage(coupleID: couple.id, postID: postID)
                let thumbPath = StoragePath.thumbnail(coupleID: couple.id, postID: postID)
                // Thumbnail first: it is what the partner's widget needs.
                try await session.backend.uploadImage(prepared.thumbnail, path: thumbPath)
                try await session.backend.uploadImage(prepared.full, path: fullPath)
                newPost.mediaPath = fullPath
                newPost.thumbPath = thumbPath
            }
            _ = try await session.backend.insertPost(newPost)
            state = .sent(partnerName: partner.displayName)
            sentCount += 1
            if image == nil { noteText = "" } else { caption = "" }
        } catch {
            state = .failed(errorKey: "composer.error.send")
        }
    }
}
