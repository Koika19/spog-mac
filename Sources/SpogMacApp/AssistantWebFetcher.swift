import Foundation
import SpogMacCore

/// Performs the optional keyless web lookup on behalf of the assistant.
/// Each request has a short timeout; failures simply yield no context.
enum AssistantWebFetcher {
    static func search(query: String, language: AppLanguage) async -> [AssistantWebResult] {
        let requests = AssistantWebSearch.makeRequests(query: query, language: language)
        guard !requests.isEmpty else { return [] }
        let language = language
        var lists = Array(repeating: [AssistantWebResult](), count: requests.count)
        await withTaskGroup(of: (Int, [AssistantWebResult]).self) { group in
            for (index, request) in requests.enumerated() {
                group.addTask {
                    guard let data = try? await fetchData(request) else {
                        return (index, [])
                    }
                    let host = request.url?.host?.lowercased() ?? ""
                    if host == "api.duckduckgo.com" {
                        return (index, AssistantWebSearch.parseDuckDuckGo(data))
                    }
                    return (index, AssistantWebSearch.parseWikipedia(data, language: language))
                }
            }
            for await (index, results) in group {
                guard lists.indices.contains(index) else { continue }
                lists[index] = results
            }
        }
        return AssistantWebSearch.merge(lists)
    }

    private static func fetchData(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}
