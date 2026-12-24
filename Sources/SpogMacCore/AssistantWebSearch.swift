import Foundation

/// One short web lookup result attached to an assistant request.
public struct AssistantWebResult: Equatable, Codable {
    public var title: String
    public var snippet: String
    public var url: String
    public var source: String

    public init(title: String, snippet: String, url: String, source: String) {
        self.title = title
        self.snippet = snippet
        self.url = url
        self.source = source
    }
}

/// Free, keyless web lookup used when "Search the web" is enabled.
/// It queries DuckDuckGo's Instant Answer API and the Wikipedia search API;
/// both are optional public services and can be unavailable or rate-limited.
public enum AssistantWebSearch {
    public static let maxQueryCharacters = 300
    public static let maxResults = 5
    public static let maxContextCharacters = 2400

    /// Builds GET requests for the user's message. Empty or very short queries
    /// (and pure one-character messages) return no requests.
    public static func makeRequests(query: String, language: AppLanguage) -> [URLRequest] {
        let trimmed = query
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")
        let clipped = String(trimmed.prefix(maxQueryCharacters))
        guard clipped.count >= 2 else { return [] }

        var requests: [URLRequest] = []
        if let ddg = duckDuckGoURL(query: clipped) {
            requests.append(makeRequest(url: ddg))
        }
        if let wiki = wikipediaSearchURL(query: clipped, language: language) {
            requests.append(makeRequest(url: wiki))
        }
        return requests
    }

    public static func duckDuckGoURL(query: String) -> URL? {
        var components = URLComponents(string: "https://api.duckduckgo.com/")
        components?.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "no_html", value: "1"),
            URLQueryItem(name: "skip_disambig", value: "1"),
            URLQueryItem(name: "t", value: "spogmac"),
        ]
        return components?.url
    }

    public static func wikipediaSearchURL(query: String, language: AppLanguage) -> URL? {
        let host = language == .ru ? "ru.wikipedia.org" : "en.wikipedia.org"
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = "/w/api.php"
        components.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "list", value: "search"),
            URLQueryItem(name: "srsearch", value: query),
            URLQueryItem(name: "srlimit", value: "3"),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "utf8", value: "1"),
        ]
        return components.url
    }

    public static func wikipediaArticleURL(title: String, language: AppLanguage) -> String {
        let host = language == .ru ? "ru.wikipedia.org" : "en.wikipedia.org"
        let encoded = title.trimmingCharacters(in: .whitespacesAndNewlines)
            .addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? title
        return "https://\(host)/wiki/\(encoded)"
    }

    private static func makeRequest(url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("SpogMac/1.0 (macOS; study assistant)", forHTTPHeaderField: "User-Agent")
        return request
    }

    // MARK: Parsing

    /// Parses the DuckDuckGo Instant Answer JSON into a few compact results.
    public static func parseDuckDuckGo(_ data: Data) -> [AssistantWebResult] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }
        var results: [AssistantWebResult] = []

        let abstract = cleanText(object["AbstractText"] as? String ?? "")
        if !abstract.isEmpty {
            let heading = cleanText(object["Heading"] as? String ?? "")
            let source = cleanText(object["AbstractSource"] as? String ?? "")
            let url = cleanText(object["AbstractURL"] as? String ?? "")
            results.append(
                AssistantWebResult(
                    title: heading.isEmpty ? (source.isEmpty ? "DuckDuckGo" : source) : heading,
                    snippet: abstract,
                    url: url,
                    source: source.isEmpty ? "DuckDuckGo" : source
                )
            )
        }

        for key in ["Results", "RelatedTopics"] {
            guard let items = object[key] as? [[String: Any]] else { continue }
            collectDuckDuckGoTopics(items, into: &results)
        }

        return Array(results.prefix(4))
    }

    private static func collectDuckDuckGoTopics(_ items: [[String: Any]], into results: inout [AssistantWebResult]) {
        for item in items {
            if let nested = item["Topics"] as? [[String: Any]] {
                collectDuckDuckGoTopics(nested, into: &results)
                continue
            }
            let text = cleanText(item["Text"] as? String ?? "")
            let url = cleanText(item["FirstURL"] as? String ?? "")
            guard !text.isEmpty || !url.isEmpty else { continue }
            let title: String
            if let range = text.range(of: " - "), text.distance(from: text.startIndex, to: range.lowerBound) <= 80 {
                title = String(text[..<range.lowerBound])
            } else {
                title = text.isEmpty ? "DuckDuckGo" : String(text.prefix(80))
            }
            results.append(
                AssistantWebResult(
                    title: title,
                    snippet: text,
                    url: url,
                    source: "DuckDuckGo"
                )
            )
            if results.count >= 4 { return }
        }
    }

    /// Parses the Wikipedia `list=search` JSON.
    public static func parseWikipedia(_ data: Data, language: AppLanguage) -> [AssistantWebResult] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let query = object["query"] as? [String: Any],
              let pages = query["search"] as? [[String: Any]] else {
            return []
        }
        var results: [AssistantWebResult] = []
        for page in pages {
            let title = cleanText(page["title"] as? String ?? "")
            guard !title.isEmpty else { continue }
            let snippet = cleanText(stripHTML(page["snippet"] as? String ?? ""))
            results.append(
                AssistantWebResult(
                    title: title,
                    snippet: snippet,
                    url: wikipediaArticleURL(title: title, language: language),
                    source: "Wikipedia"
                )
            )
        }
        return Array(results.prefix(3))
    }

    /// Merges result lists in priority order, removes duplicates and empty items.
    public static func merge(_ lists: [[AssistantWebResult]], limit: Int = maxResults) -> [AssistantWebResult] {
        var seen = Set<String>()
        var merged: [AssistantWebResult] = []
        for list in lists {
            for raw in list {
                let title = cleanText(raw.title)
                let snippet = cleanText(raw.snippet)
                let url = cleanText(raw.url)
                guard !title.isEmpty || !snippet.isEmpty else { continue }
                let key = (url.isEmpty ? title : url).lowercased()
                guard seen.insert(key).inserted else { continue }
                merged.append(
                    AssistantWebResult(
                        title: title.isEmpty ? snippet.prefix(60).description : title,
                        snippet: String(snippet.prefix(320)),
                        url: url,
                        source: raw.source
                    )
                )
                if merged.count >= limit { return merged }
            }
        }
        return merged
    }

    /// Formats results for the system prompt, keeping the total short so small
    /// local models are not overwhelmed.
    public static func renderContext(_ results: [AssistantWebResult], language: AppLanguage) -> String? {
        guard !results.isEmpty else { return nil }
        var lines: [String] = []
        for (index, result) in results.enumerated() {
            var line = "[\(index + 1)] \(result.title)"
            if !result.snippet.isEmpty {
                line += " — \(result.snippet)"
            }
            if !result.url.isEmpty {
                line += " (\(result.url))"
            }
            lines.append(line)
        }
        let text = lines.joined(separator: "\n")
        if text.count <= maxContextCharacters { return text }
        return String(text.prefix(maxContextCharacters))
    }

    // MARK: Text helpers

    public static func stripHTML(_ input: String) -> String {
        var output = ""
        output.reserveCapacity(input.count)
        var insideTag = false
        for character in input {
            if character == "<" {
                insideTag = true
            } else if character == ">" {
                insideTag = false
            } else if !insideTag {
                output.append(character)
            }
        }
        return decodeEntities(output)
    }

    private static func decodeEntities(_ input: String) -> String {
        input
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
    }

    private static func cleanText(_ input: String) -> String {
        input
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
