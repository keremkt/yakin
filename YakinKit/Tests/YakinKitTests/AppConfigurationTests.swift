import Foundation
import Testing
@testable import YakinKit

@Suite struct AppConfigurationTests {
    let base: [String: Any] = [
        AppConfiguration.Key.appGroupIdentifier: "group.com.example.yakin",
        AppConfiguration.Key.keychainAccessGroup: "ABCDE12345.com.example.yakin.shared",
    ]

    @Test func readsRequiredAndOptionalValues() throws {
        var info = base
        info[AppConfiguration.Key.supabaseURL] = "https://abc.supabase.co"
        info[AppConfiguration.Key.supabaseAnonKey] = "anon"
        let config = try AppConfiguration(infoDictionary: info)
        #expect(config.appGroupIdentifier == "group.com.example.yakin")
        #expect(config.supabaseURL?.host == "abc.supabase.co")
        #expect(config.isBackendConfigured)
    }

    @Test func backendIsOptional() throws {
        var info = base
        info[AppConfiguration.Key.supabaseURL] = ""
        info[AppConfiguration.Key.supabaseAnonKey] = "$(SUPABASE_ANON_KEY)"
        let config = try AppConfiguration(infoDictionary: info)
        #expect(config.supabaseURL == nil && config.supabaseAnonKey == nil)
        #expect(!config.isBackendConfigured)
    }

    @Test func missingAppGroupThrows() {
        var info = base
        info[AppConfiguration.Key.appGroupIdentifier] = nil
        #expect(throws: AppConfiguration.ConfigurationError.missingValue(key: AppConfiguration.Key.appGroupIdentifier)) {
            try AppConfiguration(infoDictionary: info)
        }
    }

    @Test func invalidURLThrows() {
        var info = base
        info[AppConfiguration.Key.supabaseURL] = "abc.supabase.co"
        #expect(throws: AppConfiguration.ConfigurationError.invalidURL("abc.supabase.co")) {
            try AppConfiguration(infoDictionary: info)
        }
    }
}
