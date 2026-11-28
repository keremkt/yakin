/// Widget kind identifiers, shared so the app and extensions can reload specific widgets.
public enum WidgetKind {
    /// The partner's latest photo, note or doodle (home screen).
    public static let partner = "YakinPartnerWidget"

    public static let all: [String] = [partner]
}
