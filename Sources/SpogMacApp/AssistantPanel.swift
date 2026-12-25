import Foundation
#if canImport(SwiftUI)
import SwiftUI
import AppKit
import Combine
import Security
import SpogMacCore

// MARK: - Keychain

/// Stores the optional provider API key in the macOS Keychain, never in settings.json or backups.
enum AssistantKeychain {
    private static let service = "com.spog.mac.assistant"
    private static let account = "api-key"

    static func read() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    @discardableResult
    static func save(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return delete() }
        let data = Data(trimmed.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let attributes: [String: Any] = [kSecValueData as String: data]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return true }
        if updateStatus == errSecItemNotFound {
            var add = query
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
        }
        return false
    }

    @discardableResult
    static func delete() -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}

// MARK: - Store

/// Owns assistant history, the provider key reference and streaming requests.
/// Nothing is sent until the user presses Send.
@MainActor
final class AssistantStore: ObservableObject {
    @Published private(set) var history: AssistantHistory
    @Published private(set) var isStreaming = false
    @Published var errorMessage: String?
    @Published private(set) var apiKey: String
    @Published private(set) var statusMessage: String?
    @Published private(set) var statusIsError = false
    @Published private(set) var isTesting = false

    private let historyURL: URL
    private var settings = AssistantSettings()
    private var language: AppLanguage = .current
    private var contextProvider: () -> AssistantContext = { AssistantContext() }
    private var streamTask: Task<Void, Never>?
    private var stopRequested = false
    private var keySaveFailed = false
    private var searchWarning: String?

    init(historyURL: URL) {
        self.historyURL = historyURL
        self.history = Self.loadHistory(from: historyURL)
        self.apiKey = AssistantKeychain.read()
    }

    var hasAPIKey: Bool { !apiKey.isEmpty }

    func configure(
        settings: AssistantSettings,
        language: AppLanguage,
        contextProvider: @escaping () -> AssistantContext
    ) {
        self.settings = settings
        self.language = language
        self.contextProvider = contextProvider
    }

    func setSettings(_ newSettings: AssistantSettings) {
        settings = newSettings
    }

    // MARK: History persistence

    private static func loadHistory(from url: URL) -> AssistantHistory {
        guard let data = try? Data(contentsOf: url) else { return AssistantHistory() }
        return (try? JSONDecoder().decode(AssistantHistory.self, from: data)) ?? AssistantHistory()
    }

    private func saveHistory() {
        do {
            try FileManager.default.createDirectory(
                at: historyURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(history)
            try data.write(to: historyURL, options: [.atomic])
        } catch {
            // History persistence is best effort; the chat still works in memory.
        }
    }

    // MARK: API key

    @discardableResult
    func saveAPIKey(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if AssistantKeychain.save(trimmed) {
            apiKey = trimmed
            keySaveFailed = false
            statusMessage = nil
            statusIsError = false
            return true
        }
        keySaveFailed = true
        apiKey = trimmed
        statusMessage = language == .ru
            ? "Не удалось записать ключ в связку ключей macOS."
            : "Could not save the key to the macOS Keychain."
        statusIsError = true
        return false
    }

    // MARK: Sending

    func send(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            errorMessage = language == .ru ? "Введи сообщение." : "Type a message first."
            return
        }
        guard !isStreaming else { return }
        stopRequested = false
        errorMessage = nil
        statusMessage = nil
        statusIsError = false

        history.append(AssistantChatMessage(role: .user, content: text))
        let placeholder = AssistantChatMessage(role: .assistant, content: "")
        history.append(placeholder)
        saveHistory()

        // Validate provider settings before doing an optional web lookup.
        do {
            _ = try AssistantRequestBuilder.makeRequest(
                settings: settings,
                apiKey: apiKey,
                history: history.messages,
                context: settings.includeContext ? contextProvider() : nil,
                language: language
            )
        } catch let error as AssistantError {
            failBeforeStream(error.message(for: language), placeholderID: placeholder.id)
            return
        } catch {
            failBeforeStream(error.localizedDescription, placeholderID: placeholder.id)
            return
        }

        let searchEnabled = settings.webSearchEnabled
        isStreaming = true
        streamTask = Task { [weak self] in
            await self?.prepareAndRun(
                query: text,
                searchEnabled: searchEnabled,
                assistantID: placeholder.id
            )
        }
    }

    /// Optionally looks up the question on the web, then sends the chat request.
    private func prepareAndRun(query: String, searchEnabled: Bool, assistantID: UUID) async {
        var webContext: String?
        searchWarning = nil

        if searchEnabled, query.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 {
            statusMessage = language == .ru ? "Ищу в интернете…" : "Searching the web…"
            statusIsError = false
            let results = await AssistantWebFetcher.search(query: query, language: language)
            if Task.isCancelled || stopRequested {
                finishCancelled(assistantID: assistantID, content: "")
                return
            }
            statusMessage = nil
            if results.isEmpty {
                searchWarning = language == .ru
                    ? "Поиск в интернете ничего не нашёл — отвечаю без него."
                    : "Web search found nothing — answering without it."
            } else {
                webContext = AssistantWebSearch.renderContext(results, language: language)
            }
        }

        let request: URLRequest
        do {
            request = try AssistantRequestBuilder.makeRequest(
                settings: settings,
                apiKey: apiKey,
                history: history.messages,
                context: settings.includeContext ? contextProvider() : nil,
                webContext: webContext,
                language: language
            )
        } catch let error as AssistantError {
            finishWithError(error.message(for: language), assistantID: assistantID, content: "")
            return
        } catch {
            finishWithError(error.localizedDescription, assistantID: assistantID, content: "")
            return
        }
        await run(request: request, assistantID: assistantID)
    }

    private func run(request: URLRequest, assistantID: UUID) async {
        var received = ""
        var parser = AssistantStreamParser()
        do {
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw AssistantError.network(language == .ru ? "неожиданный ответ" : "unexpected response")
            }
            guard (200..<300).contains(http.statusCode) else {
                var data = Data()
                for try await byte in bytes {
                    data.append(byte)
                    if data.count >= 8192 { break }
                }
                let detail = AssistantRequestBuilder.errorMessage(from: data)
                throw AssistantError.server(status: http.statusCode, message: detail)
            }
            for try await line in bytes.lines {
                if Task.isCancelled { throw AssistantError.cancelled }
                for event in parser.consume(line: line) {
                    switch event {
                    case .delta(let chunk):
                        received += chunk
                        updateAssistantMessage(id: assistantID, content: received)
                    case .done:
                        break
                    case .failure(let message):
                        throw AssistantError.server(status: http.statusCode, message: message)
                    }
                }
                if parser.finished { break }
            }
            if stopRequested || Task.isCancelled {
                finishCancelled(assistantID: assistantID, content: received)
            } else if received.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                finishWithError(
                    language == .ru ? "Провайдер вернул пустой ответ." : "The provider returned an empty reply.",
                    assistantID: assistantID,
                    content: received
                )
            } else {
                finish(assistantID: assistantID, content: received)
            }
        } catch let error as AssistantError {
            if error == .cancelled || stopRequested || Task.isCancelled {
                finishCancelled(assistantID: assistantID, content: received)
            } else {
                finishWithError(error.message(for: language), assistantID: assistantID, content: received)
            }
        } catch {
            if stopRequested || Task.isCancelled || (error as? URLError)?.code == .cancelled {
                finishCancelled(assistantID: assistantID, content: received)
            } else {
                finishWithError(describeNetworkError(error), assistantID: assistantID, content: received)
            }
        }
    }

    private func describeNetworkError(_ error: Error) -> String {
        let detail: String
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost:
                detail = language == .ru ? "нет подключения к интернету" : "no internet connection"
            case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
                detail = language == .ru ? "сервер недоступен" : "server is unreachable"
            case .timedOut:
                detail = language == .ru ? "истекло время ожидания" : "request timed out"
            case .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateNotYetValid:
                detail = language == .ru ? "сертификат сервера не принят" : "server certificate was rejected"
            default:
                detail = urlError.localizedDescription
            }
        } else {
            detail = error.localizedDescription
        }
        return AssistantError.network(detail).message(for: language)
    }

    private func updateAssistantMessage(id: UUID, content: String) {
        history.update(id: id, content: content)
    }

    private func finish(assistantID: UUID, content: String) {
        history.update(id: assistantID, content: content)
        saveHistory()
        isStreaming = false
        streamTask = nil
        stopRequested = false
        if let warning = searchWarning {
            statusMessage = warning
            statusIsError = false
        } else {
            statusMessage = nil
            statusIsError = false
        }
        searchWarning = nil
    }

    private func finishCancelled(assistantID: UUID, content: String) {
        if content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            history.messages.removeAll { $0.id == assistantID }
        } else {
            history.update(id: assistantID, content: content)
        }
        saveHistory()
        isStreaming = false
        streamTask = nil
        stopRequested = false
        statusMessage = language == .ru ? "Ответ остановлен." : "Reply stopped."
        statusIsError = false
        searchWarning = nil
    }

    private func finishWithError(_ message: String, assistantID: UUID, content: String) {
        if content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            history.messages.removeAll { $0.id == assistantID }
        } else {
            history.update(id: assistantID, content: content)
        }
        saveHistory()
        isStreaming = false
        streamTask = nil
        stopRequested = false
        errorMessage = message
        searchWarning = nil
    }

    private func failBeforeStream(_ message: String, placeholderID: UUID) {
        history.messages.removeAll { $0.id == placeholderID }
        saveHistory()
        errorMessage = message
    }

    func stop() {
        guard isStreaming else { return }
        stopRequested = true
        streamTask?.cancel()
    }

    func clear() {
        stop()
        stopRequested = false
        history.clear()
        saveHistory()
        errorMessage = nil
        statusMessage = nil
        statusIsError = false
        searchWarning = nil
    }

    func resetAll() {
        stop()
        stopRequested = false
        history.clear()
        saveHistory()
        _ = AssistantKeychain.delete()
        apiKey = ""
        errorMessage = nil
        statusMessage = nil
        statusIsError = false
    }

    // MARK: Connection test

    func testConnection() {
        guard !isTesting else { return }
        guard !isStreaming else { return }
        statusMessage = nil
        statusIsError = false
        let request: URLRequest
        do {
            request = try AssistantRequestBuilder.makeModelsRequest(settings: settings, apiKey: apiKey)
        } catch let error as AssistantError {
            statusMessage = error.message(for: language)
            statusIsError = true
            return
        } catch {
            statusMessage = error.localizedDescription
            statusIsError = true
            return
        }
        isTesting = true
        Task { [weak self] in
            guard let self else { return }
            defer { self.isTesting = false }
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw AssistantError.network("unexpected response")
                }
                guard (200..<300).contains(http.statusCode) else {
                    throw AssistantError.server(
                        status: http.statusCode,
                        message: AssistantRequestBuilder.errorMessage(from: data)
                    )
                }
                let count = Self.modelCount(in: data)
                self.statusIsError = false
                if let count, count > 0 {
                    self.statusMessage = self.language == .ru
                        ? "Связь есть — доступно моделей: \(count)."
                        : "Connected — \(count) models available."
                } else {
                    self.statusMessage = self.language == .ru ? "Связь есть." : "Connection works."
                }
            } catch let error as AssistantError {
                self.statusIsError = true
                self.statusMessage = error.message(for: self.language)
            } catch {
                self.statusIsError = true
                self.statusMessage = self.describeNetworkError(error)
            }
        }
    }

    private static func modelCount(in data: Data) -> Int? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if let list = object["data"] as? [[String: Any]] { return list.count }
        if let list = object["models"] as? [[String: Any]] { return list.count }
        return nil
    }
}

// MARK: - Chat view

private struct AssistantTypingDots: View {
    let tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = 0

    private let timer = Timer.publish(every: 0.42, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(tint.opacity(active(index) ? 0.95 : 0.3))
                    .frame(width: 6, height: 6)
                    .scaleEffect(active(index) && !reduceMotion ? 1.25 : 1)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: phase)
            }
        }
        .onReceive(timer) { _ in
            guard !reduceMotion else { return }
            phase = (phase + 1) % 3
        }
    }

    private func active(_ index: Int) -> Bool {
        reduceMotion || index == phase
    }
}

struct AssistantPanel: View {
    @ObservedObject var store: AssistantStore
    let settings: AssistantSettings
    let language: AppLanguage
    let accent: Color
    let onOpenSettings: () -> Void

    @State private var draft = ""
    @FocusState private var inputFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    var body: some View {
        Group {
            if !settings.isEnabled {
                disabledState
            } else {
                chatState
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Disabled / setup

    private var disabledState: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 20)
            AssistantOrbMark(accent: accent, language: language, size: 72)
            Text(tr("Помощник выключен", "Assistant is off"))
                .font(.system(size: 19, weight: .bold))
            Text(tr(
                "Личный ИИ-помощник для учёбы и дел: объяснит тему, разобьёт задачу на шаги, поможет с планом. Включи его в настройках и выбери провайдера — OpenAI, локальный Ollama или свой сервер.",
                "A personal AI helper for study and errands: explain a topic, break a task into steps, plan your day. Turn it on in Settings and pick a provider — OpenAI, local Ollama or your own server."
            ))
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 440)
            Button {
                onOpenSettings()
            } label: {
                Label(tr("Открыть настройки помощника", "Open assistant settings"), systemImage: "gearshape.fill")
            }
            .buttonStyle(PrimaryPillButtonStyle(tint: accent))
            Text(tr(
                "По умолчанию помощник ничего никуда не отправляет. Ключ хранится в связке ключей macOS.",
                "By default the assistant sends nothing anywhere. The API key stays in the macOS Keychain."
            ))
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.tertiary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 420)
            Spacer(minLength: 20)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Chat

    private var chatState: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider().opacity(0.5)
            messagesArea
            Divider().opacity(0.5)
            composer
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            AssistantOrbMark(accent: accent, language: language, size: 42, pulsing: store.isStreaming)
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Помощник", "Assistant"))
                    .font(.system(size: 17, weight: .bold))
                HStack(spacing: 6) {
                    Circle()
                        .fill(store.isStreaming ? accent : (store.errorMessage == nil ? Color.green : Color.orange))
                        .frame(width: 6, height: 6)
                    Text(subtitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if settings.includeContext {
                Label(tr("Контекст включён", "Context on"), systemImage: "paperclip")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(accent.opacity(0.12), in: Capsule())
                    .help(tr("К сообщению прикладываются ближайшие задачи и последние заметки",
                             "Upcoming tasks and recent notes are attached to your message"))
            }
            if settings.webSearchEnabled {
                Label(tr("Интернет", "Web"), systemImage: "globe")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(accent.opacity(0.12), in: Capsule())
                    .help(tr("Перед ответом вопрос ищется в Wikipedia и DuckDuckGo",
                             "The question is looked up on Wikipedia and DuckDuckGo before answering"))
            }
            Button {
                store.clear()
                inputFocused = true
            } label: {
                Label(tr("Новый чат", "New chat"), systemImage: "square.and.pencil")
            }
            .buttonStyle(SoftPillButtonStyle())
            .disabled(store.isStreaming)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
    }

    private var subtitle: String {
        if store.isStreaming {
            return tr("Печатает…", "Typing…")
        }
        if let error = store.errorMessage {
            return error
        }
        let model = settings.model.trimmingCharacters(in: .whitespacesAndNewlines)
        let provider = settings.preset.title(for: language)
        return model.isEmpty ? provider : "\(provider) · \(model)"
    }

    private var messagesArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if store.history.messages.isEmpty {
                        emptyChat
                    } else {
                        ForEach(store.history.messages) { message in
                            messageBubble(message)
                                .id(message.id)
                        }
                        if store.isStreaming, store.history.messages.last?.content.isEmpty == true {
                            HStack(spacing: 8) {
                                AssistantOrbMark(accent: accent, language: language, size: 24)
                                AssistantTypingDots(tint: accent)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .id("typing")
                        }
                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .frame(maxWidth: 900, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .onChange(of: store.history.messages.count) { _ in
                scrollToBottom(proxy, animated: !reduceMotion)
            }
            .onChange(of: store.history.messages.last?.content) { _ in
                scrollToBottom(proxy, animated: false)
            }
            .onChange(of: store.isStreaming) { _ in
                scrollToBottom(proxy, animated: !reduceMotion)
            }
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        let target: AnyHashable = store.isStreaming && store.history.messages.last?.content.isEmpty == true
            ? AnyHashable("typing")
            : AnyHashable("bottom")
        if animated {
            withAnimation(.easeOut(duration: 0.2)) {
                proxy.scrollTo(target, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(target, anchor: .bottom)
        }
    }

    private var emptyChat: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                AssistantOrbMark(accent: accent, language: language, size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(tr("Чем помочь?", "What can I help with?"))
                        .font(.system(size: 17, weight: .bold))
                    Text(tr(
                        "Спроси про учёбу, попроси план на день или разбери сложную задачу по шагам.",
                        "Ask about your studies, request a plan for the day or break a hard task into steps."
                    ))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                ForEach(suggestions, id: \.self) { prompt in
                    Button {
                        draft = ""
                        store.send(prompt)
                    } label: {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(accent)
                            Text(prompt)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.4), lineWidth: 0.75)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, 18)
    }

    private var suggestions: [String] {
        if language == .ru {
            return [
                "Составь план на день из моих задач",
                "Объясни тему простыми словами",
                "Разбей большую задачу на маленькие шаги",
                "Придумай 5 вопросов для самопроверки",
            ]
        }
        return [
            "Make a plan for today from my tasks",
            "Explain a topic in simple words",
            "Break a big task into small steps",
            "Write 5 questions to test myself",
        ]
    }

    private func messageBubble(_ message: AssistantChatMessage) -> some View {
        HStack(alignment: .top, spacing: 8) {
            if message.role == .assistant {
                AssistantOrbMark(accent: accent, language: language, size: 24)
                bubbleText(message)
                Spacer(minLength: 40)
            } else {
                Spacer(minLength: 50)
                bubbleText(message)
                Image(systemName: "person.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .background(Color.primary.opacity(0.07), in: Circle())
            }
        }
        .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
    }

    private func bubbleText(_ message: AssistantChatMessage) -> some View {
        Text(displayText(message))
            .font(.system(size: 13, weight: .regular))
            .foregroundStyle(.primary)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(message.role == .user ? accent.opacity(0.14) : Color.primary.opacity(0.055))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        message.role == .user ? accent.opacity(0.22) : Color(nsColor: .separatorColor).opacity(0.35),
                        lineWidth: 0.75
                    )
            )
    }

    private func displayText(_ message: AssistantChatMessage) -> String {
        if message.role == .assistant, message.content.isEmpty, store.isStreaming {
            return ""
        }
        return message.content
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let error = store.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.orange)
                    Text(error)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary.opacity(0.85))
                        .lineLimit(3)
                    Spacer(minLength: 6)
                    if let lastUser = store.history.messages.last(where: { $0.role == .user }) {
                        Button(tr("Повторить", "Retry")) {
                            retry(lastUser.content)
                        }
                        .buttonStyle(SoftPillButtonStyle())
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else if let status = store.statusMessage {
                Text(status)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(store.statusIsError ? Color.orange : Color.secondary)
                    .lineLimit(2)
            }

            HStack(alignment: .bottom, spacing: 10) {
                TextField(tr("Спроси что-нибудь…", "Ask anything…"), text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5))
                    .lineLimit(1...5)
                    .focused($inputFocused)
                    .onSubmit { submit() }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(
                                inputFocused ? accent.opacity(0.45) : Color(nsColor: .separatorColor).opacity(0.45),
                                lineWidth: inputFocused ? 1.1 : 0.75
                            )
                    )
                    .disabled(!settings.isEnabled)

                if store.isStreaming {
                    Button {
                        store.stop()
                    } label: {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Color.primary.opacity(0.75), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help(tr("Остановить ответ", "Stop reply"))
                    .accessibilityLabel(tr("Остановить ответ", "Stop reply"))
                } else {
                    Button {
                        submit()
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(
                                draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                    ? Color.primary.opacity(0.18)
                                    : accent,
                                in: Circle()
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .help(tr("Отправить", "Send"))
                    .accessibilityLabel(tr("Отправить", "Send"))
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 8.5, weight: .semibold))
                Text(settings.webSearchEnabled
                     ? tr(
                        "Сообщения уходят только выбранному провайдеру по нажатию «Отправить». Поиск отправляет запрос в Wikipedia и DuckDuckGo. История хранится на этом Mac.",
                        "Messages go only to your chosen provider when you press Send. Web search sends the query to Wikipedia and DuckDuckGo. History stays on this Mac."
                     )
                     : tr(
                        "Сообщения уходят только выбранному провайдеру по нажатию «Отправить». История хранится на этом Mac.",
                        "Messages go only to your chosen provider when you press Send. History stays on this Mac."
                     ))
                .lineLimit(2)
                Spacer(minLength: 0)
                if settings.includeContext {
                    Text(tr("+ задачи и заметки", "+ tasks and notes"))
                }
            }
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .frame(maxWidth: 900)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial)
    }

    private func submit() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !store.isStreaming else { return }
        draft = ""
        store.send(text)
    }

    private func retry(_ text: String) {
        guard !store.isStreaming else { return }
        // Drop the failed user message so it is not sent twice.
        if let index = store.history.messages.lastIndex(where: { $0.role == .user && $0.content == text }) {
            store.removeMessages(from: index)
        }
        store.send(text)
    }
}

extension AssistantStore {
    /// Removes messages from the given index onward (used before retrying a failed send).
    func removeMessages(from index: Int) {
        guard history.messages.indices.contains(index) else { return }
        history.messages.removeSubrange(index...)
    }
}

// MARK: - Orb mark

struct AssistantOrbMark: View {
    let accent: Color
    let language: AppLanguage
    var size: CGFloat = 28
    var pulsing: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glow = false

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [accent, accent.opacity(0.72), Color(red: 0.36, green: 0.30, blue: 0.92)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.white.opacity(0.55), Color.white.opacity(0)],
                        center: .topLeading,
                        startRadius: 0,
                        endRadius: size * 0.75
                    )
                )
            Image(systemName: "sparkles")
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .shadow(color: accent.opacity(pulsing && !reduceMotion ? 0.55 : 0.32), radius: size * 0.26)
        .scaleEffect(pulsing && !reduceMotion ? 1.04 : 1)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: pulsing)
        .accessibilityHidden(true)
    }
}

// MARK: - Floating orb

private final class AssistantOrbPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

struct AssistantOrbView: View {
    let language: AppLanguage
    let accent: Color
    let onDragBegan: () -> CGPoint
    let onDragMoved: (CGPoint) -> Void
    let onDragEnded: (Bool) -> Void

    @State private var dragStart: CGPoint?
    @State private var moved = false
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.black.opacity(0.01))
            AssistantOrbMark(accent: accent, language: language, size: 42, pulsing: true)
                .scaleEffect(hovering && !reduceMotion ? 1.08 : 1)
                .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.8), value: hovering)
        }
        .frame(width: 58, height: 58)
        .contentShape(Circle())
        .onHover { hovering = $0 }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if dragStart == nil {
                        dragStart = onDragBegan()
                        moved = false
                    }
                    let distance = hypot(value.translation.width, value.translation.height)
                    if distance > 3 { moved = true }
                    if let start = dragStart, moved {
                        onDragMoved(CGPoint(x: start.x + value.translation.width, y: start.y - value.translation.height))
                    }
                }
                .onEnded { _ in
                    let wasTap = !moved
                    dragStart = nil
                    moved = false
                    onDragEnded(wasTap)
                }
        )
        .help(tr("Помощник (перетащи, чтобы передвинуть)", "Assistant (drag to move)"))
        .accessibilityLabel(tr("Открыть помощника", "Open assistant"))
    }
}

/// Floating draggable orb that opens the assistant. Visible only while enabled in settings.
@MainActor
final class AssistantOrbController: ObservableObject {
    private var panel: AssistantOrbPanel?
    private var host: NSHostingView<AssistantOrbView>?
    private var language: AppLanguage = .current
    private var accent: Color = .accentColor
    private var onOpen: () -> Void = {}
    private var isShown = false

    private let originKey = "spog.assistant.orbOrigin"
    private let orbSize: CGFloat = 58

    func configure(language: AppLanguage, accent: Color, onOpen: @escaping () -> Void) {
        self.language = language
        self.accent = accent
        self.onOpen = onOpen
        if isShown {
            host?.rootView = makeView()
        }
    }

    func update(enabled: Bool) {
        if enabled {
            show()
        } else {
            hide()
        }
    }

    private func makeView() -> AssistantOrbView {
        AssistantOrbView(
            language: language,
            accent: accent,
            onDragBegan: { [weak self] in self?.panel?.frame.origin ?? .zero },
            onDragMoved: { [weak self] origin in self?.movePanel(to: origin) },
            onDragEnded: { [weak self] wasTap in self?.finishDrag(wasTap: wasTap) }
        )
    }

    private func show() {
        if panel == nil {
            let panel = AssistantOrbPanel(
                contentRect: CGRect(x: 0, y: 0, width: orbSize, height: orbSize),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = true
            panel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.hidesOnDeactivate = false
            panel.isReleasedWhenClosed = false
            panel.isMovable = false
            panel.animationBehavior = .none
            let hosting = NSHostingView(rootView: makeView())
            hosting.frame = CGRect(x: 0, y: 0, width: orbSize, height: orbSize)
            panel.contentView = hosting
            self.host = hosting
            self.panel = panel
        } else {
            host?.rootView = makeView()
        }
        guard let panel else { return }
        panel.setFrameOrigin(clampedOrigin(savedOrigin() ?? defaultOrigin()))
        if !isShown {
            isShown = true
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                panel.alphaValue = 1
            } else {
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.22
                    panel.animator().alphaValue = 1
                }
            }
        }
    }

    private func hide() {
        guard isShown, let panel else { return }
        isShown = false
        panel.orderOut(nil)
    }

    private func finishDrag(wasTap: Bool) {
        if wasTap {
            onOpen()
            return
        }
        if let panel {
            saveOrigin(panel.frame.origin)
        }
    }

    private func movePanel(to origin: CGPoint) {
        panel?.setFrameOrigin(clampedOrigin(origin))
    }

    // MARK: Position persistence

    private func defaultOrigin() -> CGPoint {
        let frame = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        return CGPoint(x: frame.maxX - orbSize - 26, y: frame.minY + 96)
    }

    private func savedOrigin() -> CGPoint? {
        guard let values = UserDefaults.standard.array(forKey: originKey) as? [Double], values.count == 2 else {
            return nil
        }
        return CGPoint(x: values[0], y: values[1])
    }

    private func saveOrigin(_ point: CGPoint) {
        UserDefaults.standard.set([Double(point.x), Double(point.y)], forKey: originKey)
    }

    private func clampedOrigin(_ origin: CGPoint) -> CGPoint {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return origin }
        // Keep the orb on the screen whose frame is closest to the proposed position.
        let panelRect = CGRect(origin: origin, size: CGSize(width: orbSize, height: orbSize))
        let center = CGPoint(x: panelRect.midX, y: panelRect.midY)
        let target = screens.min { a, b in
            distance(from: center, to: a.frame) < distance(from: center, to: b.frame)
        } ?? screens[0]
        let visible = target.visibleFrame
        let x = min(max(origin.x, visible.minX + 6), max(visible.minX + 6, visible.maxX - orbSize - 6))
        let y = min(max(origin.y, visible.minY + 6), max(visible.minY + 6, visible.maxY - orbSize - 6))
        return CGPoint(x: x, y: y)
    }

    private func distance(from point: CGPoint, to rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return hypot(dx, dy)
    }
}
#endif
