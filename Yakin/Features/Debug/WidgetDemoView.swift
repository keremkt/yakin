import SwiftUI
import YakinKit
import YakinUI

struct WidgetDemoView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var model: WidgetDemoModel?
    @State private var noteText = ""
    @State private var noteStyle: NoteStyle = .peach

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: YakinSpacing.l) {
                Text("demo.explainer")
                    .font(YakinFont.callout)
                    .foregroundStyle(YakinColor.textSecondary)

                if let model {
                    actions(model)
                    currentData(model)
                    installed(model)
                    if let error = model.errorMessage {
                        Text(verbatim: error)
                            .font(YakinFont.footnote)
                            .foregroundStyle(YakinColor.accent)
                    }
                }
            }
            .padding(YakinSpacing.m)
        }
        .background(YakinColor.bg)
        .navigationTitle("demo.title")
        .task {
            let model = model ?? WidgetDemoModel(store: environment.store)
            self.model = model
            await model.refresh()
        }
        .refreshable { await model?.refresh() }
        .sensoryFeedback(.success, trigger: model?.writeCount ?? 0)
    }

    @ViewBuilder
    private func actions(_ model: WidgetDemoModel) -> some View {
        Card {
            VStack(alignment: .leading, spacing: YakinSpacing.s) {
                TextField("demo.note.placeholder", text: $noteText, axis: .vertical)
                    .lineLimit(2...4)
                    .font(YakinFont.note(.body))
                    .padding(YakinSpacing.s)
                    .background(noteStyle.paperColor, in: .rect(cornerRadius: YakinRadius.small, style: .continuous))
                    .foregroundStyle(NoteStyle.inkColor)

                Picker("demo.note.style", selection: $noteStyle) {
                    ForEach(NoteStyle.allCases, id: \.self) { style in
                        Text(verbatim: style.rawValue).tag(style)
                    }
                }
                .pickerStyle(.segmented)

                PrimaryButton("demo.action.note", systemImage: "note.text") {
                    let text = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
                    model.writeNote(
                        text: text.isEmpty ? String(localized: "demo.note.default") : text,
                        style: noteStyle
                    )
                }
                PrimaryButton("demo.action.photo", systemImage: "photo") {
                    model.writePhoto(caption: String(localized: "demo.photo.caption"))
                }
                Button("demo.action.noPosts") { model.writePairedWithoutPosts() }
                    .buttonStyle(.yakinSecondary)
                Button("demo.action.waiting") { model.writeWaitingForPartner() }
                    .buttonStyle(.yakinSecondary)
                Button("demo.action.clear", role: .destructive) { model.clear() }
                    .buttonStyle(.yakinSecondary)
            }
        }
    }

    @ViewBuilder
    private func currentData(_ model: WidgetDemoModel) -> some View {
        Card(raised: true) {
            VStack(alignment: .leading, spacing: YakinSpacing.xs) {
                Text("demo.section.current").font(YakinFont.headline)
                if let snapshot = model.snapshot {
                    LabeledContent("demo.field.pairing") { Text(verbatim: snapshot.pairing.rawValue) }
                    LabeledContent("demo.field.post") {
                        Text(verbatim: snapshot.latestPartnerPost?.kind.rawValue ?? "—")
                    }
                    if let days = snapshot.daysTogether(at: .now) {
                        LabeledContent("demo.field.days") {
                            Text(days, format: .number).font(YakinFont.counter(.body))
                        }
                    }
                } else {
                    Text("demo.current.none").foregroundStyle(YakinColor.textSecondary)
                }
            }
            .font(YakinFont.callout)
        }
    }

    @ViewBuilder
    private func installed(_ model: WidgetDemoModel) -> some View {
        Card(raised: true) {
            VStack(alignment: .leading, spacing: YakinSpacing.xs) {
                Text("demo.section.installed").font(YakinFont.headline)
                if model.installedWidgets.isEmpty {
                    Text("demo.installed.none").foregroundStyle(YakinColor.textSecondary)
                } else {
                    ForEach(model.installedWidgets, id: \.self) { Text(verbatim: $0) }
                }
            }
            .font(YakinFont.callout)
        }
    }
}

#Preview {
    NavigationStack {
        WidgetDemoView()
    }
    .environment(AppEnvironment.preview())
}
