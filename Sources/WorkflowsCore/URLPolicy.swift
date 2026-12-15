import Foundation

public enum URLPolicy {
    /// Resolves address-bar input. Local loopback addresses use HTTP; other
    /// hostname-like inputs use HTTPS. Plain text becomes a Google search.
    /// External schemes are deliberately left to a separate, explicit UI action.
    public static func navigableURL(from input: String) -> URL? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        if value.lowercased() == "about:blank" { return URL(string: "about:blank") }
        if value == "::1" { return URL(string: "http://[::1]") }

        if let scheme = explicitScheme(value), ["http", "https"].contains(scheme) {
            return webURL(value)
        }
        if value.hasPrefix("//") { return webURL("https:" + value) }

        let containsWhitespace = value.rangeOfCharacter(from: .whitespacesAndNewlines) != nil
        if !containsWhitespace, !value.contains("@"),
           let candidate = webURL("https://" + value),
           let host = candidate.host, isHostnameLike(host) {
            if isLoopback(host) {
                var components = URLComponents(url: candidate, resolvingAgainstBaseURL: false)
                components?.scheme = "http"
                return components?.url
            }
            return candidate
        }

        if let scheme = explicitScheme(value) {
            // These are familiar search operators, not application protocols.
            let searchOperators: Set<String> = ["site", "filetype", "intitle", "inurl", "intext"]
            guard searchOperators.contains(scheme) else { return nil }
        }

        var search = URLComponents(string: "https://www.google.com/search")
        search?.queryItems = [URLQueryItem(name: "q", value: value)]
        return search?.url
    }

    /// Produces a restorable address, not an authentication transcript.
    /// Known credential parameters and transient OAuth responses are rejected
    /// entirely. Ordinary queries and hash-routing fragments remain intact.
    /// This is not a general detector of arbitrary secrets hidden in any URL.
    public static func persistentURL(_ url: URL) -> String? {
        if url.absoluteString.lowercased() == "about:blank" { return "about:blank" }
        guard let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host, !host.isEmpty,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }

        let queryItems = components.queryItems ?? []
        var fragmentItems: [URLQueryItem] = []
        var fragmentPath = ""
        if let fragment = components.percentEncodedFragment, fragment.contains("=") {
            let query: String
            if let questionMark = fragment.firstIndex(of: "?") {
                let path = String(fragment[..<questionMark])
                fragmentPath = path.removingPercentEncoding ?? path
                query = String(fragment[fragment.index(after: questionMark)...])
            } else {
                query = fragment
            }
            // Parse encoded separators only once, without a percent-encoded
            // property setter that can trap on invalid characters. This URL
            // is an in-memory parser placeholder and is never requested.
            let encodedQuery = query.replacingOccurrences(of: "#", with: "%23")
            let fragmentQuery = URLComponents(string: "https://fragment.invalid/?" + encodedQuery)
            fragmentItems = fragmentQuery?.queryItems ?? []
        }
        let items = queryItems + fragmentItems
        let names = Set(items.map { normalizedParameter($0.name) })
        guard names.isDisjoint(with: sensitiveParameterNames) else { return nil }

        let pathParts = Set((components.path + "/" + fragmentPath).lowercased().split(separator: "/").map(String.init))
        let authPathParts: Set<String> = [
            "oauth", "oauth2", "authorize", "authorization", "callback", "auth",
            "signin", "login", "signin-oidc", "saml", "acs"
        ]
        let isAuthenticationPath = !pathParts.isDisjoint(with: authPathParts)
        if names.contains("code"), names.contains("state") || isAuthenticationPath {
            return nil
        }
        if isAuthenticationPath, names.contains("clientid"), names.contains("redirecturi") {
            return nil
        }

        // Userinfo must never be copied into exports or the session document.
        components.user = nil
        components.password = nil
        components.scheme = scheme
        return components.url?.absoluteString
    }

    private static let sensitiveParameterNames: Set<String> = [
        "accesstoken", "refreshtoken", "idtoken", "token", "authtoken",
        "authorization", "authorizationcode", "authorizationtoken", "sessiontoken", "oauthcode", "jwt",
        "oauthtoken", "oauthverifier", "clientsecret", "password", "passwd",
        "secret", "apikey", "credentials", "credential", "samlresponse",
        "samlrequest", "xamzsignature", "xgoogsignature"
    ]

    private static func normalizedParameter(_ value: String) -> String {
        value.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    private static func webURL(_ value: String) -> URL? {
        guard let components = URLComponents(string: value),
              let scheme = components.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              let host = components.host, !host.isEmpty,
              host.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              let url = components.url else { return nil }
        return url
    }

    private static func explicitScheme(_ value: String) -> String? {
        guard let colon = value.firstIndex(of: ":") else { return nil }
        let prefix = value[..<colon]
        guard let first = prefix.first, first.isASCII, first.isLetter,
              prefix.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "+-.".contains($0)) }) else {
            return nil
        }
        return prefix.lowercased()
    }

    private static func isHostnameLike(_ host: String) -> Bool {
        host.contains(".") || host.contains(":") || host.lowercased() == "localhost"
    }

    private static func isLoopback(_ host: String) -> Bool {
        let lower = host.lowercased()
        if lower == "localhost" || lower.hasSuffix(".localhost") || lower == "::1" || lower == "[::1]" {
            return true
        }
        let octets = lower.split(separator: ".", omittingEmptySubsequences: false)
        return octets.count == 4 && octets.first == "127"
            && octets.allSatisfy { part in
                guard let number = Int(part) else { return false }
                return (0...255).contains(number)
            }
    }
}
