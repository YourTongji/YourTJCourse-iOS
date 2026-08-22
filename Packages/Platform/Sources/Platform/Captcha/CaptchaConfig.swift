import Foundation

/// Configuration for captcha providers supported by the app.
public enum CaptchaConfig: Sendable {
    /// Self-hosted Cap widget, identified by its full API endpoint
    /// (server URL + site key, trailing slash included).
    case cap(apiEndpoint: String)
    /// Tongji captcha with an action name.
    case tongjiCaptcha(action: String)

    /// Base URL used for the generated HTML page. Cap runs on our own
    /// infrastructure, so the page points at the Cap server origin.
    var htmlBaseURL: URL? {
        switch self {
        case let .cap(apiEndpoint):
            var components = URLComponents(string: apiEndpoint)
            components?.path = ""
            components?.query = nil
            return components?.url
        case .tongjiCaptcha:
            return nil
        }
    }
}
