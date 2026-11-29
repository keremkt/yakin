import SwiftUI
import YakinFeatures
import YakinKit
import YakinUI

/// Note mode: write on colored paper (CLAUDE.md §5.2: New York Italic).
struct NoteComposer: View {
    @Bindable var composer: ComposerModel
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: YakinSpacing.m) {
            TextField("camera.note.placeholder", text: $composer.noteText, axis: .vertical)
                .font(YakinFont.note(.title2))
                .foregroundStyle(NoteStyle.inkColor)
                .lineLimit(3...10)
                .focused($focused)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            HStack(spacing: YakinSpacing.s) {
                ForEach(NoteStyle.allCases, id: \.self) { style in
                    Button {
                        withAnimation(.spring(duration: 0.25)) { composer.noteStyle = style }
                    } label: {
                        Circle()
                            .fill(style.paperColor)
                            .frame(width: 30, height: 30)
                            .overlay(Circle().strokeBorder(NoteStyle.inkColor.opacity(composer.noteStyle == style ? 0.8 : 0.15), lineWidth: 2))
                    }
                    .accessibilityLabel(Text(LocalizedStringKey("note.style.\(style.rawValue)")))
                    .accessibilityAddTraits(composer.noteStyle == style ? .isSelected : [])
                }
                Spacer()
                Text(composer.noteRemaining, format: .number)
                    .font(YakinFont.counter(.caption))
                    .foregroundStyle(NoteStyle.inkColor.opacity(0.5))
            }
        }
        .padding(YakinSpacing.l)
        .background(composer.noteStyle.paperColor)
        .onAppear { focused = true }
    }
}
