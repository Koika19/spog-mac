import XCTest
@testable import SpogMacCore

final class AssistantTests: XCTestCase {
    func testSettingsDefaultsAreOptIn() throws {
        let defaults = AssistantSettings()
        XCTAssertTrue(defaults.isEnabled)
        XCTAssertEqual(defaults.preset, .ollama)
        XCTAssertEqual(defaults.baseURL, "http://localhost:11434/v1")
        XCTAssertEqual(defaults.model, "smollm2:135m")
        XCTAssertFalse(defaults.includeContext)
        XCTAssertTrue(defaults.showOrb)
        XCTAssertFalse(defaults.webSearchEnabled)

        var settings = defaults
        settings.applyPreset(.openAI)
        XCTAssertEqual(settings.baseURL, "https://api.openai.com/v1")
        XCTAssertEqual(settings.model, "gpt-4o-mini")
    }

    func testSettingsDecodeLegacyAndCorruptFields() throws {
        let empty = try JSONDecoder().decode(AssistantSettings.self, from: Data("{}".utf8))
        // Empty JSON should decode to the new defaults (enabled with Ollama)
        XCTAssertTrue(empty.isEnabled)
        XCTAssertEqual(empty.preset, .ollama)
        XCTAssertEqual(empty.baseURL, "http://localhost:11434/v1")
        XCTAssertEqual(empty.model, "smollm2:135m")

        let partial = try JSONDecoder().decode(
            AssistantSettings.self,
            from: Data(#"{"isEnabled":true,"preset":"ollama"}"#.utf8)
        )
        XCTAssertTrue(partial.isEnabled)
        XCTAssertEqual(partial.preset, .ollama)
        XCTAssertEqual(partial.baseURL, "http://localhost:11434/v1")
        XCTAssertEqual(partial.model, "smollm2:135m")
        XCTAssertFalse(partial.webSearchEnabled)

        let badPreset = try JSONDecoder().decode(
            AssistantSettings.self,
            from: Data(#"{"preset":"unknown-provider","baseURL":"https://example.com/v1"}"#.utf8)
        )
        XCTAssertEqual(badPreset.preset, .ollama)
        XCTAssertEqual(badPreset.baseURL, "https://example.com/v1")
        XCTAssertTrue(badPreset.isEnabled)
    }

    func testEndpointValidation() {
        XCTAssertNotNil(AssistantEndpoint.validatedBaseURL("https://api.openai.com/v1"))
        XCTAssertNotNil(AssistantEndpoint.validatedBaseURL(" https://example.com/v1/ "))
        XCTAssertNotNil(AssistantEndpoint.validatedBaseURL("http://localhost:11434/v1"))
        XCTAssertNotNil(AssistantEndpoint.validatedBaseURL("http://127.0.0.1:8080/v1"))
        XCTAssertNotNil(AssistantEndpoint.validatedBaseURL("http://[::1]:8080/v1"))
        XCTAssertNil(AssistantEndpoint.validatedBaseURL("http://example.com/v1"))
        XCTAssertNil(AssistantEndpoint.validatedBaseURL("ftp://example.com/v1"))
        XCTAssertNil(AssistantEndpoint.validatedBaseURL("not a url"))
        XCTAssertNil(AssistantEndpoint.validatedBaseURL(""))

        XCTAssertEqual(
            AssistantEndpoint.chatCompletionsURL(baseURL: "https://api.openai.com/v1")?.absoluteString,
            "https://api.openai.com/v1/chat/completions"
        )
        XCTAssertEqual(
            AssistantEndpoint.chatCompletionsURL(baseURL: "https://api.openai.com/v1/")?.absoluteString,
            "https://api.openai.com/v1/chat/completions"
        )
        XCTAssertEqual(
            AssistantEndpoint.chatCompletionsURL(baseURL: "http://localhost:11434/v1/chat/completions")?.absoluteString,
            "http://localhost:11434/v1/chat/completions"
        )
        XCTAssertEqual(
            AssistantEndpoint.modelsURL(baseURL: "https://api.openai.com/v1")?.absoluteString,
            "https://api.openai.com/v1/models"
        )
    }

    func testRequestBuilderValidatesAndBuildsPayload() throws {
        let history = [
            AssistantChatMessage(role: .user, content: "Привет"),
            AssistantChatMessage(role: .assistant, content: "Здравствуй!"),
            AssistantChatMessage(role: .user, content: "Составь план"),
        ]
        let base = AssistantSettings(isEnabled: true, preset: .openAI, includeContext: false)
        XCTAssertThrowsError(try AssistantRequestBuilder.makeRequest(settings: base, apiKey: "", history: history, language: .ru)) {
            XCTAssertEqual($0 as? AssistantError, .missingAPIKey)
        }
        var noModel = base
        noModel.model = "   "
        XCTAssertThrowsError(try AssistantRequestBuilder.makeRequest(settings: noModel, apiKey: "k", history: history, language: .ru)) {
            XCTAssertEqual($0 as? AssistantError, .missingModel)
        }
        var badURL = base
        badURL.baseURL = "http://example.com/v1"
        XCTAssertThrowsError(try AssistantRequestBuilder.makeRequest(settings: badURL, apiKey: "k", history: history, language: .ru)) {
            XCTAssertEqual($0 as? AssistantError, .invalidBaseURL)
        }
        XCTAssertThrowsError(try AssistantRequestBuilder.makeRequest(settings: base, apiKey: "k", history: [], language: .ru)) {
            XCTAssertEqual($0 as? AssistantError, .emptyMessage)
        }

        let context = AssistantContext(
            taskLines: ["Экзамен по матанализу — завтра"],
            noteLines: ["Повторить пределы"],
            focusLine: "25 мин"
        )
        var withContext = base
        withContext.includeContext = true
        let request = try AssistantRequestBuilder.makeRequest(
            settings: withContext,
            apiKey: "secret",
            history: history,
            context: context,
            language: .en
        )
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.absoluteString, "https://api.openai.com/v1/chat/completions")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer secret")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try XCTUnwrap(request.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(json["model"] as? String, "gpt-4o-mini")
        XCTAssertEqual(json["stream"] as? Bool, true)
        let messages = try XCTUnwrap(json["messages"] as? [[String: String]])
        XCTAssertEqual(messages.count, 4)
        XCTAssertEqual(messages.first?["role"], "system")
        XCTAssertTrue(messages.first?["content"]?.contains("English") == true)
        XCTAssertTrue(messages.first?["content"]?.contains("Экзамен по матанализу") == true)
        XCTAssertEqual(messages[1]["content"], "Привет")
        XCTAssertEqual(messages.last?["role"], "user")

        // Local provider works without a key; context is omitted when disabled.
        let local = AssistantSettings(isEnabled: true, preset: .ollama, includeContext: false)
        let localRequest = try AssistantRequestBuilder.makeRequest(
            settings: local,
            apiKey: "",
            history: history,
            context: context,
            language: .ru
        )
        XCTAssertNil(localRequest.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(localRequest.url?.absoluteString, "http://localhost:11434/v1/chat/completions")
        let localJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(localRequest.httpBody)) as? [String: Any])
        let localMessages = try XCTUnwrap(localJSON["messages"] as? [[String: String]])
        XCTAssertFalse(localMessages.first?["content"]?.contains("Экзамен по матанализу") == true)
        XCTAssertTrue(localMessages.first?["content"]?.contains("русском") == true)
    }

    func testModelsRequestBuilder() throws {
        let settings = AssistantSettings(isEnabled: true, preset: .ollama)
        let request = try AssistantRequestBuilder.makeModelsRequest(settings: settings, apiKey: "")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.absoluteString, "http://localhost:11434/v1/models")

        let cloud = AssistantSettings(isEnabled: true, preset: .openAI)
        XCTAssertThrowsError(try AssistantRequestBuilder.makeModelsRequest(settings: cloud, apiKey: "")) {
            XCTAssertEqual($0 as? AssistantError, .missingAPIKey)
        }
    }

    func testStreamParserHandlesDeltasDoneAndErrors() {
        var parser = AssistantStreamParser()
        XCTAssertEqual(parser.consume(line: ": keep-alive"), [])
        XCTAssertEqual(parser.consume(line: "event: message"), [])
        XCTAssertEqual(parser.consume(line: ""), [])
        XCTAssertEqual(
            parser.consume(line: #"data: {"choices":[{"delta":{"content":"При"}}]}"#),
            [.delta("При")]
        )
        XCTAssertEqual(
            parser.consume(line: #"data: {"choices":[{"delta":{"content":"вет"}}]}"#),
            [.delta("вет")]
        )
        XCTAssertEqual(parser.consume(line: "data: [DONE]"), [.done])
        XCTAssertTrue(parser.finished)
        XCTAssertEqual(parser.consume(line: "data: not-json"), [])
        XCTAssertEqual(
            parser.consume(line: #"data: {"error":{"message":"quota"}}"#),
            [.failure("quota")]
        )
    }

    func testStreamParserHandlesWholeBodies() {
        var parser = AssistantStreamParser()
        let plain = Data(#"{"choices":[{"message":{"content":"Привет"}}]}"#.utf8)
        XCTAssertEqual(parser.consume(body: plain), [.delta("Привет")])

        let sse = Data("data: {\"choices\":[{\"delta\":{\"content\":\"A\"}}]}\n\ndata: [DONE]\n".utf8)
        XCTAssertEqual(parser.consume(sse: sse), [.delta("A"), .done])
    }

    func testHistoryCapsAndRequestWindow() {
        var history = AssistantHistory()
        for index in 0..<(AssistantHistory.maxStoredMessages + 5) {
            history.append(AssistantChatMessage(role: index % 2 == 0 ? .user : .assistant, content: "m\(index)"))
        }
        XCTAssertEqual(history.messages.count, AssistantHistory.maxStoredMessages)
        XCTAssertEqual(history.messages.first?.content, "m5")

        let requestWindow = history.requestMessages()
        XCTAssertEqual(requestWindow.count, AssistantHistory.maxRequestMessages)
        XCTAssertEqual(requestWindow.last?.content, "m\(AssistantHistory.maxStoredMessages + 4)")

        var withEmpty = AssistantHistory(messages: [
            AssistantChatMessage(role: .user, content: "   "),
            AssistantChatMessage(role: .user, content: String(repeating: "a", count: AssistantHistory.maxMessageCharacters + 50)),
        ])
        let clipped = withEmpty.requestMessages()
        XCTAssertEqual(clipped.count, 1)
        XCTAssertEqual(clipped[0].content.count, AssistantHistory.maxMessageCharacters)

        let id = withEmpty.messages[1].id
        withEmpty.update(id: id, content: "ok")
        XCTAssertEqual(withEmpty.messages[1].content, "ok")
        withEmpty.clear()
        XCTAssertTrue(withEmpty.isEmpty)
    }

    func testContextRenderingAndLimit() {
        XCTAssertNil(AssistantContext().rendered(language: .ru))

        let context = AssistantContext(
            taskLines: ["Задача 1", "Задача 2"],
            noteLines: ["Заметка"],
            focusLine: "25 мин"
        )
        let ru = context.rendered(language: .ru)
        XCTAssertTrue(ru?.contains("Фокус: 25 мин") == true)
        XCTAssertTrue(ru?.contains("- Задача 1") == true)
        XCTAssertTrue(ru?.contains("Последние заметки:") == true)
        let en = context.rendered(language: .en)
        XCTAssertTrue(en?.contains("Upcoming tasks:") == true)

        let limited = context.rendered(language: .ru, limit: 12)
        XCTAssertEqual(limited?.count, 12)
    }

    func testAssistantSettingsPersistInAppSettings() throws {
        var settings = AppSettings()
        XCTAssertTrue(settings.assistant.isEnabled)
        settings.assistant = AssistantSettings(
            isEnabled: true,
            preset: .custom,
            baseURL: "https://example.com/v1",
            model: "my-model",
            includeContext: true,
            showOrb: false,
            webSearchEnabled: true
        )
        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded.assistant, settings.assistant)

        let old = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(old.assistant, AssistantSettings())
    }
}
