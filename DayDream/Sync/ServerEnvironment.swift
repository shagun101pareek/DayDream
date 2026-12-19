import Foundation

/// Resolves API and collaboration endpoints for Debug / Release / overrides.
enum ServerEnvironment: Sendable {
    case localDevelopment
    case custom(apiBaseURL: URL, collabWebSocketURL: URL)

    /// Defaults to the local Nest backend. Override with Info.plist keys or
    /// launch arguments for TestFlight / staging hosts.
    static var current: ServerEnvironment {
        if let api = url(fromInfoPlistKey: "DayDreamAPIBaseURL"),
           let ws = url(fromInfoPlistKey: "DayDreamCollabWebSocketURL") {
            return .custom(apiBaseURL: api, collabWebSocketURL: ws)
        }

        if let apiArg = ProcessInfo.processInfo.environment["DAYDREAM_API_BASE_URL"],
           let wsArg = ProcessInfo.processInfo.environment["DAYDREAM_COLLAB_WS_URL"],
           let api = URL(string: apiArg),
           let ws = URL(string: wsArg) {
            return .custom(apiBaseURL: api, collabWebSocketURL: ws)
        }

        return .localDevelopment
    }

    var apiConfiguration: APIConfiguration {
        switch self {
        case .localDevelopment:
            return .simulatorDefault
        case .custom(let apiBaseURL, _):
            return APIConfiguration(baseURL: apiBaseURL)
        }
    }

    var collabWebSocketURL: URL {
        switch self {
        case .localDevelopment:
            return URL(string: "ws://127.0.0.1:3000/collab")!
        case .custom(_, let collabWebSocketURL):
            return collabWebSocketURL
        }
    }

    var displayHost: String {
        apiConfiguration.baseURL.host ?? apiConfiguration.baseURL.absoluteString
    }

    private static func url(fromInfoPlistKey key: String) -> URL? {
        guard
            let raw = Bundle.main.object(forInfoDictionaryKey: key) as? String,
            !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            let url = URL(string: raw)
        else { return nil }
        return url
    }
}
