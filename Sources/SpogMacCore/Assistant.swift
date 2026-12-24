import Foundation

/// Presets for OpenAI-compatible chat providers. The user always supplies the
/// endpoint and model; nothing is sent anywhere until they press Send.
public enum AssistantProviderPreset: String, Codable, CaseIterable, Identifiable {
    case openAI
    case ollama
    case custom

    public var id: String { rawValue }

    public func title(for language: AppLanguage) -> String {
        switch (self, language) {
        case (.openAI, .ru): return "OpenAI"
        case (.openAI, .en): return "OpenAI"
        case (.ollama, .ru): return "Ollama (локально)"
        case (.ollama, .en): return "Ollama (local)"
        case (.custom, .ru): return "Свой сервер"
        case (.custom, .en): return "Custom server"
        }
    }

    public func details(for language: AppLanguage) -> String {
        switch (self, language) {
        case (.openAI, .ru): return "Облачный API OpenAI, нужен ключ"
        case (.openAI, .en): return "OpenAI cloud API, API key required"
        case (.ollama, .ru): return "Локальная модель на этом Mac без ключа и лимитов: по умолчанию smollm2:135m (~270 МБ); поиск в интернете включается ниже"
        case (.ollama, .en): return "Local model on this Mac with no key or request limits: the lightest smollm2:135m (~270 MB) by default; web search can be enabled below"
        case (.custom, .ru): return "Любой OpenAI-совместимый адрес (HTTPS или localhost)"
        case (.custom, .en): return "Any OpenAI-compatible endpoint (HTTPS or localhost)"
        }
    }

    public var defaultBaseURL: String {
        switch self {
        case .openAI: return "https://api.openai.com/v1"
        case .ollama: return "http://localhost:11434/v1"
        case .custom: return ""
        }
    }

    public var defaultModel: String {
        switch self {
        case .openAI: return "gpt-4o-mini"
        case .ollama: return "smollm2:135m"
        case .custom: return ""
        }
    }

    public var requiresAPIKey: Bool {
        self == .openAI
    }

    public var canUseWithoutKey: Bool {
        self != .openAI
    }
}

/// Preferences for the built-in AI assistant, stored in settings.json.
/// Disabled by default: the user opts in and configures a provider explicitly.
public struct AssistantSettings: Codable, Equatable {
    public var isEnabled: Bool
    public var preset: AssistantProviderPreset
    public var baseURL: String
    public var model: String
    /// When true, the current tasks and quick notes are attached to the request.
    public var includeContext: Bool
    /// Floating assistant orb on screen while the assistant is enabled.
    public var showOrb: Bool
    /// When true, the latest message is looked up on the web (Wikipedia and
    /// DuckDuckGo, no API key) before the request is sent to the provider.
    public var webSearchEnabled: Bool

    public init(
        isEnabled: Bool = true,
        preset: AssistantProviderPreset = .ollama,
        baseURL: String? = nil,
        model: String? = nil,
        includeContext: Bool = false,
        showOrb: Bool = true,
        webSearchEnabled: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.preset = preset
        self.baseURL = baseURL ?? preset.defaultBaseURL
        self.model = model ?? preset.defaultModel
        self.includeContext = includeContext
        self.showOrb = showOrb
        self.webSearchEnabled = webSearchEnabled
    }

    public mutating func applyPreset(_ newPreset: AssistantProviderPreset) {
        preset = newPreset
        baseURL = newPreset.defaultBaseURL
        model = newPreset.defaultModel
    }

    public var isValidEndpoint: Bool {
        AssistantEndpoint.chatCompletionsURL(baseURL: baseURL) != nil
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, preset, baseURL, model, includeContext, showOrb, webSearchEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        let preset = (try? container.decodeIfPresent(AssistantProviderPreset.self, forKey: .preset)) ?? .ollama
        let baseURL = try container.decodeIfPresent(String.self, forKey: .baseURL) ?? preset.defaultBaseURL
        let model = try container.decodeIfPresent(String.self, forKey: .model) ?? preset.defaultModel
        let includeContext = try container.decodeIfPresent(Bool.self, forKey: .includeContext) ?? false
        let showOrb = try container.decodeIfPresent(Bool.self, forKey: .showOrb) ?? true
        let webSearchEnabled = try container.decodeIfPresent(Bool.self, forKey: .webSearchEnabled) ?? false
        self.init(
            isEnabled: isEnabled,
            preset: preset,
            baseURL: baseURL,
            model: model,
            includeContext: includeContext,
            showOrb: showOrb,
            webSearchEnabled: webSearchEnabled
        )
    }
}

/// URL rules for provider endpoints: HTTPS anywhere, plain HTTP only on loopback.
public enum AssistantEndpoint {
    public static func validatedBaseURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(),
              let host = components.host?.lowercased(),
              !host.isEmpty else { return nil }
        switch scheme {
        case "https":
            return components.url
        case "http":
            let loopback = host == "localhost" || host == "127.0.0.1" || host == "::1" || host == "[::1]"
            return loopback ? components.url : nil
        default:
            return nil
        }
    }

    public static func chatCompletionsURL(baseURL: String) -> URL? {
        guard var url = validatedBaseURL(baseURL) else { return nil }
        let path = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.hasSuffix("chat/completions") { return url }
        url.appendPathComponent("chat/completions")
        return url
    }

    public static func modelsURL(baseURL: String) -> URL? {
        guard var url = validatedBaseURL(baseURL) else { return nil }
        let path = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.hasSuffix("models") { return url }
        url.appendPathComponent("models")
        return url
    }
}

// MARK: - Conversation model

public enum AssistantRole: String, Codable {
    case user
    case assistant
}

public struct AssistantChatMessage: Identifiable, Codable, Equatable {
    public let id: UUID
    public var role: AssistantRole
    public var content: String
    public var createdAt: Date

    public init(id: UUID = UUID(), role: AssistantRole, content: String, createdAt: Date = Date()) {
        self.id = id
        self.role = role
        self.content = content
        self.createdAt = createdAt
    }
}

/// Persisted chat history, capped in memory and in requests.
public struct AssistantHistory: Codable, Equatable {
    public var messages: [AssistantChatMessage]

    public static let maxStoredMessages = 200
    public static let maxRequestMessages = 20
    public static let maxMessageCharacters = 12_000

    public init(messages: [AssistantChatMessage] = []) {
        self.messages = Array(messages.suffix(AssistantHistory.maxStoredMessages))
    }

    private enum CodingKeys: String, CodingKey {
        case messages
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decoded = (try? container.decodeIfPresent([AssistantChatMessage].self, forKey: .messages)) ?? []
        self.init(messages: decoded)
    }

    public var isEmpty: Bool { messages.isEmpty }

    public mutating func append(_ message: AssistantChatMessage) {
        messages.append(message)
        if messages.count > AssistantHistory.maxStoredMessages {
            messages.removeFirst(messages.count - AssistantHistory.maxStoredMessages)
        }
    }

    public mutating func update(id: UUID, content: String) {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[index].content = content
    }

    public mutating func clear() {
        messages = []
    }

    /// Recent non-empty messages that fit the per-request budget.
    public func requestMessages(limit: Int = AssistantHistory.maxRequestMessages) -> [AssistantChatMessage] {
        messages
            .filter { !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .suffix(max(limit, 1))
            .map { message in
                var copy = message
                if copy.content.count > AssistantHistory.maxMessageCharacters {
                    copy.content = String(copy.content.suffix(AssistantHistory.maxMessageCharacters))
                }
                return copy
            }
    }
}

// MARK: - Context

/// Optional user-approved summary of study context attached to a request.
public struct AssistantContext: Equatable {
    public var taskLines: [String]
    public var noteLines: [String]
    public var focusLine: String?

    public init(taskLines: [String] = [], noteLines: [String] = [], focusLine: String? = nil) {
        self.taskLines = taskLines
        self.noteLines = noteLines
        self.focusLine = focusLine
    }

    public var isEmpty: Bool {
        taskLines.isEmpty && noteLines.isEmpty && (focusLine?.isEmpty ?? true)
    }

    public func rendered(language: AppLanguage, limit: Int = 3000) -> String? {
        guard !isEmpty else { return nil }
        var parts: [String] = []
        if let focusLine, !focusLine.isEmpty {
            parts.append((language == .ru ? "Фокус: " : "Focus: ") + focusLine)
        }
        if !taskLines.isEmpty {
            let header = language == .ru ? "Ближайшие задачи:" : "Upcoming tasks:"
            parts.append(header + "\n" + taskLines.map { "- \($0)" }.joined(separator: "\n"))
        }
        if !noteLines.isEmpty {
            let header = language == .ru ? "Последние заметки:" : "Recent notes:"
            parts.append(header + "\n" + noteLines.map { "- \($0)" }.joined(separator: "\n"))
        }
        let text = parts.joined(separator: "\n\n")
        if text.count <= limit { return text }
        return String(text.prefix(max(limit, 0)))
    }
}

// MARK: - Errors

public enum AssistantError: Error, Equatable, LocalizedError {
    case missingModel
    case invalidBaseURL
    case missingAPIKey
    case emptyMessage
    case server(status: Int, message: String)
    case network(String)
    case cancelled

    public func message(for language: AppLanguage) -> String {
        switch (self, language) {
        case (.missingModel, .ru): return "Укажи модель в настройках помощника."
        case (.missingModel, .en): return "Set a model in the assistant settings."
        case (.invalidBaseURL, .ru): return "Нужен HTTPS-адрес или локальный http://localhost."
        case (.invalidBaseURL, .en): return "Use an HTTPS address or local http://localhost."
        case (.missingAPIKey, .ru): return "Нужен API-ключ провайдера."
        case (.missingAPIKey, .en): return "An API key is required."
        case (.emptyMessage, .ru): return "Введи сообщение."
        case (.emptyMessage, .en): return "Type a message first."
        case let (.server(status, message), .ru):
            return "Провайдер ответил ошибкой \(status)\(message.isEmpty ? "" : ": \(message)")."
        case let (.server(status, message), .en):
            return "Provider returned error \(status)\(message.isEmpty ? "" : ": \(message)")."
        case let (.network(detail), .ru): return "Нет связи с провайдером: \(detail)"
        case let (.network(detail), .en): return "Could not reach the provider: \(detail)"
        case (.cancelled, .ru): return "Запрос остановлен."
        case (.cancelled, .en): return "Request stopped."
        }
    }

    public var errorDescription: String? {
        message(for: .en)
    }
}

// MARK: - Request builder

public enum AssistantRequestBuilder {
    public static let timeout: TimeInterval = 120

    public static func systemPrompt(
        language: AppLanguage,
        includeContext: Bool,
        context: AssistantContext?,
        webContext: String? = nil
    ) -> String {
        var lines: [String] = []
        if language == .ru {
            lines.append("Ты — интеллектуальный помощник Spog Mac, созданный для поддержки учебы и продуктивной работы. Отвечай информативно, структурированно и дружелюбно на русском языке.")
            lines.append("Твоя цель — помогать пользователю решать задачи, отвечать на вопросы и предоставлять полезную информацию. Будь точным в фактах, но не бойся признавать, если чего-то не знаешь.")
            lines.append("Представляй сложные темы в виде четких, логически связанных пунктов. Если задача требует нескольких шагов, предоставь пошаговый план.")
            lines.append("Сохраняйте баланс между полнотой ответа и его лаконичностью — давай достаточно информации, но не перегружай пользователя деталями.")
            if includeContext {
                lines.append("Пользователь предоставил контекст из приложения Spog Mac. Используй эту информацию для более релевантных ответов, но не пересказывай ее дословно без необходимости.")
            }
            if let webContext, !webContext.isEmpty {
                lines.append("Ниже приведены актуальные результаты поиска в интернете. Опирайся на них при формировании ответов, указывай источники и указывай, если в результатах нет нужной информации.")
            }
        } else {
            lines.append("You are the intelligent Spog Mac assistant designed to support learning and productive work. Respond informatively, structured and friendly in English.")
            lines.append("Your goal is to help users solve problems, answer questions, and provide useful information. Be factual but don't hesitate to admit when you don't know something.")
            lines.append("Present complex topics as clear, logically connected points. If a task requires multiple steps, provide a step-by-step plan.")
            lines.append("Maintain a balance between completeness and conciseness — provide enough information but don't overwhelm the user with unnecessary details.")
            if includeContext {
                lines.append("The user provided context from the Spog Mac app. Use this information for more relevant responses but don't repeat it verbatim without purpose.")
            }
            if let webContext, !webContext.isEmpty {
                lines.append("Below are current web search results. Ground your responses in them, cite sources, and indicate when the results don't contain the answer.")
            }
        }
        if includeContext, let rendered = context?.rendered(language: language) {
            lines.append("")
            lines.append(language == .ru ? "КОНТЕКСТ ПРИЛОЖЕНИЯ:" : "APP CONTEXT:")
            lines.append(rendered)
        }
        if let webContext, !webContext.isEmpty {
            lines.append("")
            lines.append(language == .ru ? "РЕЗУЛЬТАТЫ ПОИСКА В ИНТЕРНЕТЕ:" : "WEB SEARCH RESULTS:")
            lines.append(webContext)
        }
        return lines.joined(separator: "\n")
    }

    public static func makeRequest(
        settings: AssistantSettings,
        apiKey: String,
        history: [AssistantChatMessage],
        context: AssistantContext? = nil,
        webContext: String? = nil,
        language: AppLanguage
    ) throws -> URLRequest {
        let model = settings.model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty else { throw AssistantError.missingModel }
        guard let url = AssistantEndpoint.chatCompletionsURL(baseURL: settings.baseURL) else {
            throw AssistantError.invalidBaseURL
        }
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if settings.preset.requiresAPIKey && key.isEmpty {
            throw AssistantError.missingAPIKey
        }
        let allowed = history.filter { !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !allowed.isEmpty else { throw AssistantError.emptyMessage }

        var payloadMessages: [[String: String]] = [
            [
                "role": "system",
                "content": systemPrompt(
                    language: language,
                    includeContext: settings.includeContext,
                    context: settings.includeContext ? context : nil,
                    webContext: settings.webSearchEnabled ? webContext : nil
                ),
            ],
        ]
        for message in allowed.suffix(AssistantHistory.maxRequestMessages) {
            var content = message.content
            if content.count > AssistantHistory.maxMessageCharacters {
                content = String(content.suffix(AssistantHistory.maxMessageCharacters))
            }
            payloadMessages.append(["role": message.role.rawValue, "content": content])
        }

        let body: [String: Any] = [
            "model": model,
            "messages": payloadMessages,
            "stream": true,
        ]
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        if !key.isEmpty {
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        return request
    }

    /// Checks the provider's model list endpoint.
    public static func makeModelsRequest(settings: AssistantSettings, apiKey: String) throws -> URLRequest {
        guard let url = AssistantEndpoint.modelsURL(baseURL: settings.baseURL) else {
            throw AssistantError.invalidBaseURL
        }
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if settings.preset.requiresAPIKey && key.isEmpty {
            throw AssistantError.missingAPIKey
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if !key.isEmpty {
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    /// Extracts a human-readable message from a JSON error body.
    public static func errorMessage(from data: Data) -> String {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines).prefix(240).description ?? ""
        }
        if let error = object["error"] as? [String: Any], let message = error["message"] as? String {
            return message
        }
        if let error = object["error"] as? String { return error }
        if let message = object["message"] as? String { return message }
        return ""
    }
}

// MARK: - Streaming parser

public enum AssistantStreamEvent: Equatable {
    case delta(String)
    case done
    case failure(String)
}

/// Parses OpenAI-compatible SSE (`data: {...}`) lines and plain JSON replies.
public struct AssistantStreamParser {
    public private(set) var finished = false

    public init() {}

    /// Feeds one line (or a whole plain-JSON body) and returns the events it contains.
    public mutating func consume(line rawLine: String) -> [AssistantStreamEvent] {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty, !line.hasPrefix(":") else { return [] }
        if line.hasPrefix("event:") || line.hasPrefix("id:") || line.hasPrefix("retry:") {
            return []
        }
        let payload: String
        if line.hasPrefix("data:") {
            payload = String(line.dropFirst(5)).trimmingCharacters(in: .whitespacesAndNewlines)
        } else if line.hasPrefix("{") {
            payload = line
        } else {
            return []
        }
        guard !payload.isEmpty else { return [] }
        if payload == "[DONE]" {
            finished = true
            return [.done]
        }
        guard let data = payload.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }
        if let error = object["error"] {
            if let dict = error as? [String: Any], let message = dict["message"] as? String {
                return [.failure(message)]
            }
            if let text = error as? String {
                return [.failure(text)]
            }
            return [.failure("")]
        }
        guard let choices = object["choices"] as? [[String: Any]], let first = choices.first else {
            return []
        }
        if let delta = first["delta"] as? [String: Any], let content = delta["content"] as? String, !content.isEmpty {
            return [.delta(content)]
        }
        if let message = first["message"] as? [String: Any], let content = message["content"] as? String, !content.isEmpty {
            return [.delta(content)]
        }
        return []
    }

    /// Parses a complete non-streaming response body.
    public mutating func consume(body: Data) -> [AssistantStreamEvent] {
        guard let text = String(data: body, encoding: .utf8) else { return [] }
        return text.split(whereSeparator: \.isNewline).flatMap { consume(line: String($0)) }
    }

    /// Parses a complete SSE body.
    public mutating func consume(sse: Data) -> [AssistantStreamEvent] {
        consume(body: sse)
    }
}
