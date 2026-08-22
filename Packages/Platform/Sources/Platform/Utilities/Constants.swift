import Foundation

/// App-wide constants for the YourTJCourse iOS app.
///
/// API base URLs are configured at build time via `Config/*.xcconfig`
/// and exposed through `Info.plist`. The defaults here correspond to
/// the production environment.
public enum AppConstants {

    // MARK: - API

    /// The base URL for the YourTJCourse API.
    /// Override at build time via `API_BASE` in `.xcconfig`.
    public static let apiBaseURL: URL = {
        let production = URL(
            string: "https://jcourse.yourtj.de"
        ) ?? AppConstants.fallbackURL
        guard let configValue = Bundle.main.object(
            forInfoDictionaryKey: "API_BASE"
        ) as? String, let url = URL(string: configValue) else {
            return production
        }
        return url
    }()

    /// The base URL for the Credit service.
    /// Override at build time via `CREDIT_API_BASE` in `.xcconfig`.
    public static let creditBaseURL: URL = {
        let production = URL(
            string: "https://core.credit.yourtj.de"
        ) ?? AppConstants.fallbackURL
        guard let configValue = Bundle.main.object(
            forInfoDictionaryKey: "CREDIT_API_BASE"
        ) as? String, let url = URL(string: configValue) else {
            return production
        }
        return url
    }()

    // MARK: - Captcha

    /// Full Cap API endpoint (server + site key, trailing slash included),
    /// consumed by the startup-gate captcha widget. Override at build time
    /// via `CAP_API_ENDPOINT` in `.xcconfig`.
    public static let capAPIEndpoint: String = {
        let production = "https://cap.yourtj.de/776360bdff/"
        guard let configValue = Bundle.main.object(
            forInfoDictionaryKey: "CAP_API_ENDPOINT"
        ) as? String else {
            return production
        }

        let trimmed = configValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? production : trimmed
    }()

    /// The base URL for Tongji image captcha challenges.
    /// Override at build time via `TONGJI_CAPTCHA_BASE` in `.xcconfig`.
    public static let tongjiCaptchaBaseURL: URL = {
        let production = URL(
            string: "https://captcha.07211024.xyz"
        ) ?? AppConstants.fallbackURL
        guard let configValue = Bundle.main.object(
            forInfoDictionaryKey: "TONGJI_CAPTCHA_BASE"
        ) as? String, let url = URL(string: configValue) else {
            return production
        }
        return url
    }()

    // MARK: - App Group

    /// App group identifier for shared UserDefaults / Keychain access
    /// between the main app and extensions.
    public static let appGroupIdentifier = "group.com.yourtj.course"

    // MARK: - Internal

    /// A guaranteed-valid fallback URL used when the production URL
    /// constant cannot be constructed (should never happen in practice).
    private static let fallbackURL = URL(fileURLWithPath: "/")
}
