import Foundation

/// Values injected at build time from the xcconfig files through each target's Info.plist.
///
/// Info.plist keys:
/// - `YakinAppGroupIdentifier`: `group.<bundle-prefix>.yakin`
/// - `YakinKeychainAccessGroup`: `<team-id>.<bundle-prefix>.yakin.shared`
/// - `YakinSupabaseURL`, `YakinSupabaseAnonKey`: from the git-ignored `Config.xcconfig`
public struct AppConfiguration: Sendable, Equatable {
    public enum ConfigurationError: Error, Equatable {
        case missingValue(key: String)
        case invalidURL(String)
    }

    public enum Key {
        public static let appGroupIdentifier = "YakinAppGroupIdentifier"
        public static let keychainAccessGroup = "YakinKeychainAccessGroup"
        public static let supabaseURL = "YakinSupabaseURL"
        public static let supabaseAnonKey = "YakinSupabaseAnonKey"
        public static let appStoreURL = "YakinAppStoreURL"
    }

    public var appGroupIdentifier: String
    public var keychainAccessGroup: String
    /// `nil` until `Config.xcconfig` is filled in. Features that need the backend check this.
    public var supabaseURL: URL?
    public var supabaseAnonKey: String?
    /// App Store page for invite messages; nil until the app is listed.
    public var appStoreURL: URL?

    public init(appGroupIdentifier: String, keychainAccessGroup: String, supabaseURL: URL?, supabaseAnonKey: String?, appStoreURL: URL? = nil) {
        self.appGroupIdentifier = appGroupIdentifier
        self.keychainAccessGroup = keychainAccessGroup
        self.supabaseURL = supabaseURL
        self.supabaseAnonKey = supabaseAnonKey
        self.appStoreURL = appStoreURL
    }

    /// Builds the configuration from an Info.plist dictionary.
    /// The App Group and keychain group are required; the Supabase values are optional.
    public init(infoDictionary: [String: Any]) throws {
        func required(_ key: String) throws -> String {
            guard let value = Self.nonEmptyString(infoDictionary[key]) else {
                throw ConfigurationError.missingValue(key: key)
            }
            return value
        }
        appGroupIdentifier = try required(Key.appGroupIdentifier)
        keychainAccessGroup = try required(Key.keychainAccessGroup)

        if let urlString = Self.nonEmptyString(infoDictionary[Key.supabaseURL]) {
            guard let url = URL(string: urlString), url.scheme == "https" || url.scheme == "http", url.host != nil else {
                throw ConfigurationError.invalidURL(urlString)
            }
            supabaseURL = url
        } else {
            supabaseURL = nil
        }
        supabaseAnonKey = Self.nonEmptyString(infoDictionary[Key.supabaseAnonKey])
        appStoreURL = Self.nonEmptyString(infoDictionary[Key.appStoreURL]).flatMap(URL.init(string:))
    }

    /// Reads the configuration of the running target (app or extension).
    public static func current(bundle: Bundle = .main) throws -> AppConfiguration {
        try AppConfiguration(infoDictionary: bundle.infoDictionary ?? [:])
    }

    public var isBackendConfigured: Bool { supabaseURL != nil && supabaseAnonKey != nil }

    /// Treats empty strings and unexpanded build settings like `$(SUPABASE_URL)` as missing.
    private static func nonEmptyString(_ value: Any?) -> String? {
        guard let string = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !string.isEmpty, !string.hasPrefix("$(") else { return nil }
        return string
    }
}
