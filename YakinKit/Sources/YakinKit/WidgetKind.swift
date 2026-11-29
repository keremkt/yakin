/// Widget kind identifiers, shared so the app and extensions can reload specific widgets.
public enum WidgetKind {
    /// The partner's latest photo, note or doodle (home screen).
    public static let partner = "YakinPartnerWidget"
    /// Lock screen, rectangular: "📷 Elif sent a photo" or the latest note.
    public static let lockScreenPost = "YakinLockScreenPost"
    /// Lock screen, circular: days together.
    public static let lockScreenDays = "YakinLockScreenDays"

    public static let all: [String] = [partner, lockScreenPost, lockScreenDays]
}
