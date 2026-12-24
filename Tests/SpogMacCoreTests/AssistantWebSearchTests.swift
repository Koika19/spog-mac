import XCTest
@testable import SpogMacCore

final class AssistantWebSearchTests: XCTestCase {
    func testRequestBuilderUsesKeylessHTTPSProviders() throws {
        let ru = AssistantWebSearch.makeRequests(query: "что такое фотосинтез", language: .ru)
        XCTAssertEqual(ru.count, 2)
        let ddg = try XCTUnwrap(ru.first?.url)
        XCTAssertEqual(ddg.host, "api.duckduckgo.com")
        XCTAssertEqual(ddg.scheme, "https")
        XCTAssertEqual(try queryValue("q", in: ddg), "что такое фотосинтез")
        XCTAssertEqual(try queryValue("format", in: ddg), "json")

        let wiki = try XCTUnwrap(ru.last?.url)
        XCTAssertEqual(wiki.host, "ru.wikipedia.org")
        XCTAssertEqual(wiki.path, "/w/api.php")
        XCTAssertEqual(try queryValue("srsearch", in: wiki), "что такое фотосинтез")
        XCTAssertEqual(try queryValue("list", in: wiki), "search")

        let en = AssistantWebSearch.makeRequests(query: "what is photosynthesis", language: .en)
        XCTAssertEqual(en.last?.url?.host, "en.wikipedia.org")
        XCTAssertTrue(ru.allSatisfy { $0.httpMethod == "GET" && $0.value(forHTTPHeaderField: "User-Agent") != nil })

        XCTAssertTrue(AssistantWebSearch.makeRequests(query: " ", language: .ru).isEmpty)
        XCTAssertTrue(AssistantWebSearch.makeRequests(query: "a", language: .en).isEmpty)
        let long = AssistantWebSearch.makeRequests(query: String(repeating: "x", count: 600), language: .en)
        XCTAssertEqual(try queryValue("q", in: XCTUnwrap(long.first?.url)).count, AssistantWebSearch.maxQueryCharacters)
    }

    func testWikipediaArticleURLEscapesSpaces() {
        XCTAssertEqual(
            AssistantWebSearch.wikipediaArticleURL(title: "Фотосинтез", language: .ru),
            "https://ru.wikipedia.org/wiki/%D0%A4%D0%BE%D1%82%D0%BE%D1%81%D0%B8%D0%BD%D1%82%D0%B5%D0%B7"
        )
        XCTAssertEqual(
            AssistantWebSearch.wikipediaArticleURL(title: "Solar energy", language: .en),
            "https://en.wikipedia.org/wiki/Solar%20energy"
        )
    }

    func testDuckDuckGoParsingHandlesAbstractAndNestedTopics() throws {
        let json = #"""
        {
          "Heading": "Фотосинтез",
          "AbstractText": "Процесс преобразования энергии света.",
          "AbstractSource": "Wikipedia",
          "AbstractURL": "https://ru.wikipedia.org/wiki/Фотосинтез",
          "RelatedTopics": [
            {"Text": "Хлоропласт - органелла клетки", "FirstURL": "https://example.org/chloroplast"},
            {"Topics": [
              {"Text": "Пигмент - окрашенное вещество", "FirstURL": "https://example.org/pigment"}
            ]}
          ]
        }
        """#
        let results = AssistantWebSearch.parseDuckDuckGo(Data(json.utf8))
        XCTAssertEqual(results.count, 3)
        XCTAssertEqual(results[0].title, "Фотосинтез")
        XCTAssertEqual(results[0].snippet, "Процесс преобразования энергии света.")
        XCTAssertEqual(results[0].url, "https://ru.wikipedia.org/wiki/Фотосинтез")
        XCTAssertEqual(results[0].source, "Wikipedia")
        XCTAssertEqual(results[1].title, "Хлоропласт")
        XCTAssertEqual(results[1].source, "DuckDuckGo")
        XCTAssertEqual(results[2].title, "Пигмент")
        XCTAssertEqual(results[2].url, "https://example.org/pigment")
        XCTAssertTrue(AssistantWebSearch.parseDuckDuckGo(Data("not json".utf8)).isEmpty)
        XCTAssertTrue(AssistantWebSearch.parseDuckDuckGo(Data("{}".utf8)).isEmpty)
    }

    func testWikipediaParsingStripsHTMLAndDecodesEntities() throws {
        let json = #"""
        {
          "query": {
            "search": [
              {"title": "Фотосинтез", "snippet": "<span class=\"searchmatch\">Фотосинтез</span> &quot;процесс&quot; &amp; <b>свет</b>"},
              {"title": "Хлоропласт", "snippet": "Органелла"},
              {"title": "", "snippet": "Пустой заголовок"}
            ]
          }
        }
        """#
        let results = AssistantWebSearch.parseWikipedia(Data(json.utf8), language: .ru)
        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results[0].title, "Фотосинтез")
        XCTAssertEqual(results[0].snippet, "Фотосинтез \"процесс\" & свет")
        XCTAssertEqual(results[0].url, AssistantWebSearch.wikipediaArticleURL(title: "Фотосинтез", language: .ru))
        XCTAssertEqual(results[0].source, "Wikipedia")
        XCTAssertEqual(results[1].title, "Хлоропласт")
        XCTAssertTrue(AssistantWebSearch.parseWikipedia(Data("{}".utf8), language: .en).isEmpty)
    }

    func testMergeDeduplicatesCapsAndRendersContext() {
        let a = AssistantWebResult(title: "A", snippet: "Первый", url: "https://example.org/a", source: "Wikipedia")
        let duplicate = AssistantWebResult(title: "A again", snippet: "Дубль", url: "HTTPS://example.org/a", source: "DuckDuckGo")
        let b = AssistantWebResult(title: "B", snippet: String(repeating: "b", count: 500), url: "", source: "DuckDuckGo")
        let c = AssistantWebResult(title: "C", snippet: "", url: "", source: "DuckDuckGo")
        let d = AssistantWebResult(title: "D", snippet: "Четвёртый", url: "https://example.org/d", source: "DuckDuckGo")
        let e = AssistantWebResult(title: "E", snippet: "Пятый", url: "https://example.org/e", source: "DuckDuckGo")
        let f = AssistantWebResult(title: "F", snippet: "Шестой", url: "https://example.org/f", source: "DuckDuckGo")

        let merged = AssistantWebSearch.merge([[a, duplicate], [b, c, d, e, f]], limit: 4)
        XCTAssertEqual(merged.map(\.title), ["A", "B", "C", "D"])
        XCTAssertLessThanOrEqual(merged[1].snippet.count, 320)

        let rendered = AssistantWebSearch.renderContext(merged, language: .ru)
        XCTAssertTrue(rendered?.contains("[1] A — Первый (https://example.org/a)") == true)
        XCTAssertTrue(rendered?.contains("(https://example.org/d)") == true)
        XCTAssertNil(AssistantWebSearch.renderContext([], language: .ru))

        let long = (0..<10).map { AssistantWebResult(title: "T\($0)", snippet: String(repeating: "x", count: 500), url: "", source: "S") }
        let limited = AssistantWebSearch.renderContext(long, language: .en)
        XCTAssertEqual(limited?.count, AssistantWebSearch.maxContextCharacters)
    }

    func testRequestBuilderIncludesWebContextOnlyWhenEnabled() throws {
        let history = [AssistantChatMessage(role: .user, content: "Кто изобрёл радио?")]
        var settings = AssistantSettings(isEnabled: true, preset: .ollama, webSearchEnabled: true)
        let web = "[1] Радио — изобрёл Попов (https://ru.wikipedia.org/wiki/Радио)"
        let request = try AssistantRequestBuilder.makeRequest(
            settings: settings,
            apiKey: "",
            history: history,
            webContext: web,
            language: .ru
        )
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
        let messages = try XCTUnwrap(body["messages"] as? [[String: String]])
        let prompt = try XCTUnwrap(messages.first?["content"])
        XCTAssertTrue(prompt.contains("РЕЗУЛЬТАТЫ ПОИСКА В ИНТЕРНЕТЕ:"))
        XCTAssertTrue(prompt.contains("Попов"))
        XCTAssertTrue(prompt.contains("указывай источники"))

        settings.webSearchEnabled = false
        let noWeb = try AssistantRequestBuilder.makeRequest(
            settings: settings,
            apiKey: "",
            history: history,
            webContext: web,
            language: .ru
        )
        let noWebBody = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(noWeb.httpBody)) as? [String: Any])
        let noWebMessages = try XCTUnwrap(noWebBody["messages"] as? [[String: String]])
        let noWebPrompt = try XCTUnwrap(noWebMessages.first?["content"])
        XCTAssertFalse(noWebPrompt.contains("Попов"))
        XCTAssertFalse(noWebPrompt.contains("РЕЗУЛЬТАТЫ ПОИСКА"))

        // Empty web results are ignored even when the toggle is on.
        let empty = try AssistantRequestBuilder.makeRequest(
            settings: AssistantSettings(isEnabled: true, preset: .ollama, webSearchEnabled: true),
            apiKey: "",
            history: history,
            webContext: "",
            language: .ru
        )
        let emptyBody = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(empty.httpBody)) as? [String: Any])
        let emptyMessages = try XCTUnwrap(emptyBody["messages"] as? [[String: String]])
        XCTAssertFalse(emptyMessages.first?["content"]?.contains("РЕЗУЛЬТАТЫ ПОИСКА") == true)
    }

    func testWebSearchSettingDefaultsOffAndPersists() throws {
        let legacy = try JSONDecoder().decode(AssistantSettings.self, from: Data("{}".utf8))
        XCTAssertFalse(legacy.webSearchEnabled)

        let enabled = try JSONDecoder().decode(
            AssistantSettings.self,
            from: Data(#"{"isEnabled":true,"preset":"ollama","webSearchEnabled":true}"#.utf8)
        )
        XCTAssertTrue(enabled.webSearchEnabled)

        var settings = AppSettings()
        settings.assistant = enabled
        let decoded = try JSONDecoder().decode(AppSettings.self, from: try JSONEncoder().encode(settings))
        XCTAssertTrue(decoded.assistant.webSearchEnabled)
    }

    private func queryValue(_ name: String, in url: URL) throws -> String {
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let item = try XCTUnwrap(components.queryItems?.first { $0.name == name })
        return try XCTUnwrap(item.value)
    }
}
