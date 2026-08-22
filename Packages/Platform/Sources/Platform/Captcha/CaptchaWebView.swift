import SwiftUI
import WebKit

/// A SwiftUI wrapper around WKWebView for captcha verification.
///
/// Loads a minimal HTML page with the captcha widget and communicates
/// the token back via `WKScriptMessageHandler`.
public struct CaptchaWebView: UIViewRepresentable {
    let config: CaptchaConfig
    let onToken: @MainActor (String) -> Void
    let onError: @MainActor (CaptchaError) -> Void

    public init(
        config: CaptchaConfig,
        onToken: @escaping @MainActor (String) -> Void,
        onError: @escaping @MainActor (CaptchaError) -> Void
    ) {
        self.config = config
        self.onToken = onToken
        self.onError = onError
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(onToken: onToken, onError: onError)
    }

    public func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let userContentController = WKUserContentController()

        userContentController.add(
            context.coordinator,
            name: CaptchaMessageHandler.name
        )

        config.userContentController = userContentController

        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = true
        config.defaultWebpagePreferences = preferences

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false

        loadCaptcha(in: webView)

        return webView
    }

    public func updateUIView(_ webView: WKWebView, context: Context) {
        // No-op; the captcha is loaded once on creation.
    }

    // MARK: - HTML Generation

    private func loadCaptcha(in webView: WKWebView) {
        let html = CaptchaHTMLBuilder.build(for: config)
        webView.loadHTMLString(html, baseURL: config.htmlBaseURL)
    }
}

// MARK: - Coordinator

extension CaptchaWebView {
    public final class Coordinator: NSObject, WKScriptMessageHandler {
        private let onToken: @MainActor (String) -> Void
        private let onError: @MainActor (CaptchaError) -> Void

        init(
            onToken: @escaping @MainActor (String) -> Void,
            onError: @escaping @MainActor (CaptchaError) -> Void
        ) {
            self.onToken = onToken
            self.onError = onError
        }

        public func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard message.name == CaptchaMessageHandler.name else { return }

            let result: CaptchaResult
            if let token = message.body as? String, !token.isEmpty {
                result = .success(token)
            } else if let dict = message.body as? [String: Any],
                      let errorMessage = dict["error"] as? String {
                result = .failure(.providerError(errorMessage))
            } else {
                result = .failure(.invalidToken)
            }

            // WKScriptMessageHandler can be called from a background thread;
            // dispatch to the main actor since callbacks typically update UI state.
            Task { @MainActor in
                switch result {
                case let .success(token):
                    onToken(token)
                case let .failure(error):
                    onError(error)
                }
            }
        }
    }
}

// MARK: - Internal Types

private enum CaptchaResult {
    case success(String)
    case failure(CaptchaError)
}

private enum CaptchaMessageHandler {
    static let name = "captchaBridge"
}

// MARK: - HTML Builder

private enum CaptchaHTMLBuilder {
    /// Widget sources are pinned so upstream releases cannot change
    /// behavior without an explicit version bump here.
    private enum WidgetSource {
        static let cap = "https://cdn.jsdelivr.net/npm/@cap.js/widget@0.1.57/cap.min.js"
        static let tongji = "https://captcha.tongji.edu.cn/captcha/script/api.js"
    }

    static func build(for config: CaptchaConfig) -> String {
        switch config {
        case let .cap(apiEndpoint):
            capHTML(apiEndpoint: apiEndpoint)
        case .tongjiCaptcha:
            tongjiHTML()
        }
    }

    private static func capHTML(apiEndpoint: String) -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
            <meta name="viewport" content="width=device-width, initial-scale=1, user-scalable=no">
            <script src="\(WidgetSource.cap)"></script>
            <style>
                body { margin: 0; display: flex; justify-content: center; align-items: center; min-height: 100vh; background: transparent; }
            </style>
        </head>
        <body>
            <cap-widget
                data-cap-api-endpoint="\(apiEndpoint)"
                data-cap-i18n-initial-state="确认你是真人"
                data-cap-i18n-verifying-label="正在验证..."
                data-cap-i18n-solved-label="你是真人"
                data-cap-i18n-error-label="出错了，请重试"
            ></cap-widget>
            <script>
                const widget = document.querySelector('cap-widget');
                widget.addEventListener('solve', (event) => {
                    window.webkit.messageHandlers.\(CaptchaMessageHandler.name).postMessage(event.detail.token);
                });
                widget.addEventListener('error', (event) => {
                    window.webkit.messageHandlers.\(CaptchaMessageHandler.name).postMessage({ error: event.detail.message || 'Widget error' });
                });
                window.addEventListener('error', function(e) {
                    if (e.target && e.target.src) {
                        window.webkit.messageHandlers.\(CaptchaMessageHandler.name).postMessage({ error: 'Failed to load ' + e.target.src });
                        return;
                    }
                    window.webkit.messageHandlers.\(CaptchaMessageHandler.name).postMessage({ error: e.message || 'Unknown error' });
                }, true);
            </script>
        </body>
        </html>
        """
    }

    private static func tongjiHTML() -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
            <meta name="viewport" content="width=device-width, initial-scale=1, user-scalable=no">
            <script src="\(WidgetSource.tongji)"></script>
            <style>
                body { margin: 0; display: flex; justify-content: center; align-items: center; min-height: 100vh; background: transparent; }
            </style>
        </head>
        <body>
            <div id="captcha-container"></div>
            <script>
                function tongjiCallback(token) {
                    window.webkit.messageHandlers.\(CaptchaMessageHandler.name).postMessage(token);
                }
                function initCaptcha() {
                    if (typeof turnstile !== 'undefined') {
                        turnstile.render('#captcha-container', {
                            callback: tongjiCallback
                        });
                    } else {
                        window.webkit.messageHandlers.\(CaptchaMessageHandler.name).postMessage({ error: 'Captcha SDK not loaded' });
                    }
                }
                document.addEventListener('DOMContentLoaded', initCaptcha);
                window.addEventListener('error', function(e) {
                    window.webkit.messageHandlers.\(CaptchaMessageHandler.name).postMessage({ error: e.message || 'Unknown error' });
                });
            </script>
        </body>
        </html>
        """
    }
}

// MARK: - Errors

/// Errors that can occur during captcha verification.
public enum CaptchaError: Error, Sendable {
    /// The captcha provider returned an error message.
    case providerError(String)
    /// The received token was empty or invalid.
    case invalidToken
    /// The captcha widget failed to load.
    case loadFailed(description: String)
}

extension CaptchaError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case let .providerError(message):
            "验证码错误：\(message)"
        case .invalidToken:
            "收到的验证码无效。"
        case let .loadFailed(description):
            "验证码加载失败：\(description)"
        }
    }
}
