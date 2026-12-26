import Foundation
import Combine
import SwiftUI
import WatchKit

/// 一条历史记录：用户问题 + 思考过程 + 回答，带时间戳与当轮配置元信息
struct HistoryRecord: Codable, Identifiable {
    let id: UUID
    let date: Date
    let question: String
    let reasoning: String
    let answer: String
    /// 当轮使用的模型（旧记录可能没有，解码后为 nil）
    let model: String?
    /// 当轮思考档位 rawValue（旧记录可能没有）
    let thinking: String?
    /// 当轮是否联网搜索（旧记录可能没有）
    let searched: Bool?

    init(id: UUID = UUID(),
         date: Date = Date(),
         question: String,
         reasoning: String,
         answer: String,
         model: String? = nil,
         thinking: String? = nil,
         searched: Bool? = nil) {
        self.id = id
        self.date = date
        self.question = question
        self.reasoning = reasoning
        self.answer = answer
        self.model = model
        self.thinking = thinking
        self.searched = searched
    }
}

@MainActor
class ChatViewModel: ObservableObject {
    /// API Key 来源
    enum KeySource {
        case keychain
        case none
    }

    @Published var inputText: String = ""
    @Published var responseText: String = ""
    /// 最近一次发送的用户消息（显示在回答区顶部）
    @Published var lastUserMessage: String?
    /// 思考过程（thinking 模式下的推理文本，流式更新）
    @Published var reasoningText: String = ""
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var conversationHistory: [Message] = []
    /// 历史记录（第二页展示，新的在前）
    @Published var historyRecords: [HistoryRecord] = []
    /// 本轮用量与费用提示（完成后显示）
    @Published var usageText: String?
    /// 当前是否处于断网状态（由真实请求结果驱动，初始为 false）
    @Published var isOffline: Bool = false
    /// API Key 是否已正确配置
    @Published var isKeyConfigured: Bool = false
    /// API Key 当前存放位置（设置页显示）
    @Published var keySource: KeySource = .none

    /// 当前选择的模型：deepseek-v4-pro（更强）或 deepseek-flash（V4.1-Flash，更快更省）
    @Published var selectedModel: String = "deepseek-v4-pro" {
        didSet { Self.defaults.set(selectedModel, forKey: Self.kModel) }
    }
    /// 思考强度档位：关 / 低 / 高 / 最高
    @Published var thinkingEffort: ThinkingEffort = .off {
        didSet { Self.defaults.set(thinkingEffort.rawValue, forKey: Self.kThinking) }
    }
    /// 联网搜索开关
    @Published var searchEnabled: Bool = false {
        didSet { Self.defaults.set(searchEnabled, forKey: Self.kSearch) }
    }
    /// 发给 API 的上下文长度上限（消息条数，0 = 不限）
    @Published var contextLimit: Int = 20 {
        didSet { Self.defaults.set(contextLimit, forKey: Self.kContext) }
    }
    /// 界面语言覆盖：system / zh-Hans / en（重启后生效）
    @Published var languageOverride: String = "system" {
        didSet {
            Self.defaults.set(languageOverride, forKey: Self.kLanguage)
            if languageOverride == "system" {
                UserDefaults.standard.removeObject(forKey: "AppleLanguages")
            } else {
                UserDefaults.standard.set([languageOverride], forKey: "AppleLanguages")
            }
        }
    }

    private static let defaults = UserDefaults.standard
    private static let kHistory = "conversationHistory"
    private static let kRecords = "historyRecords"
    private static let kModel = "selectedModel"
    private static let kThinking = "thinkingEffort"
    private static let kSearch = "searchEnabled"
    private static let kContext = "contextLimit"
    private static let kLanguage = "languageOverride"
    /// 历史记录最多保留条数
    private static let maxRecords = 100
    /// 本地会话上下文最多保留条数（防止 UserDefaults 无限膨胀）
    private static let maxStoredHistory = 200

    private var apiService: DeepSeekAPIService
    private let requestKeeper = RequestKeeper()
    private var currentTask: Task<Void, Never>?
    /// 流式 UI 节流时间戳（50ms 最多刷新一次界面）
    private var lastDeltaFlush = Date.distantPast
    private var lastReasoningFlush = Date.distantPast

    init(apiKey: String? = nil) {
        // 优先从钥匙串读取，其次从 Info.plist 内置配置导入并存入钥匙串
        let derived: (key: String, source: KeySource)
        if let injected = apiKey {
            derived = (injected, .keychain)
            KeychainStore.save(injected)
        } else {
            derived = Self.deriveKey()
        }
        // 先完成所有存储属性的初始化（apiService 是唯一无默认值的属性），
        // 之后才能通过 self 读取其他属性
        self.apiService = DeepSeekAPIService(apiKey: derived.key)
        isKeyConfigured = derived.source == .keychain
        keySource = derived.source
        if !isKeyConfigured {
            errorMessage = String(localized: "error.api_key_missing")
        }

        // 恢复持久化的设置
        if let saved = Self.defaults.string(forKey: Self.kModel) {
            if saved == "deepseek-v4-pro" {
                selectedModel = saved
            } else if saved == "deepseek-flash" || saved == "deepseek-v4-flash" {
                // 旧 ID deepseek-v4-flash 已更名为 deepseek-flash，做一次静默迁移
                selectedModel = "deepseek-flash"
            }
        }
        if let raw = Self.defaults.string(forKey: Self.kThinking),
           let effort = ThinkingEffort(rawValue: raw) {
            thinkingEffort = effort
        }
        searchEnabled = Self.defaults.bool(forKey: Self.kSearch)
        // 用 object(forKey:) 判断“是否曾经保存过”：integer(forKey:) 在键不存在时会返回 0，
        // 而 0 恰好代表“不限”，会把首次启动的默认值 20 误改成“不限”。
        if let savedContext = Self.defaults.object(forKey: Self.kContext) as? Int,
           [10, 20, 40, 0].contains(savedContext) {
            contextLimit = savedContext
        }
        if let savedLanguage = Self.defaults.string(forKey: Self.kLanguage),
           ["system", "zh-Hans", "en"].contains(savedLanguage) {
            languageOverride = savedLanguage
        }

        // 恢复上次的会话
        if let data = Self.defaults.data(forKey: Self.kHistory),
           let history = try? JSONDecoder().decode([Message].self, from: data) {
            conversationHistory = history
            if let lastAnswer = history.last(where: { $0.role == "assistant" }) {
                responseText = lastAnswer.content
            }
            lastUserMessage = history.last(where: { $0.role == "user" })?.content
        }

        // 恢复历史记录
        if let data = Self.defaults.data(forKey: Self.kRecords),
           let records = try? JSONDecoder().decode([HistoryRecord].self, from: data) {
            historyRecords = records
        }
        // 网络状态不再用 NWPathMonitor 探测：watchOS 上它会误报（尤其通过
        // iPhone 蓝牙联网时），改为以真实请求结果为准（见 sendMessage 的 catch）
    }

    /// 从钥匙串或内置配置推导 API Key；内置配置有效时自动存入钥匙串
    private static func deriveKey() -> (key: String, source: KeySource) {
        if let keychainKey = KeychainStore.load() {
            let cleaned = cleanKey(keychainKey)
            if isUsableKey(cleaned) {
                return (cleaned, .keychain)
            }
            // 兼容旧版本可能把示例占位符存进钥匙串的情况
            KeychainStore.clear()
        }
        let raw = Bundle.main.object(forInfoDictionaryKey: "DeepSeekAPIKey") as? String ?? ""
        let cleaned = cleanKey(raw)
        if isUsableKey(cleaned) {
            KeychainStore.save(cleaned)
            return (cleaned, .keychain)
        }
        return ("", .none)
    }

    /// 去掉首尾空白和双引号（xcconfig 会把引号当字面量烘焙进 plist）
    private static func cleanKey(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\"", with: "")
    }

    /// 空值、未展开的 "$(...)" 字面量和示例占位符都视为未配置，避免误存进钥匙串
    private static func isUsableKey(_ key: String) -> Bool {
        !key.isEmpty
            && !key.contains("$(")
            && key != "sk-REPLACE_ME"
            && key != "sk-REPLACE_WITH_YOUR_KEY"
    }

    /// 发送入口：任务句柄存下来以便停止
    func send() {
        currentTask?.cancel()
        currentTask = Task { await self.sendMessage() }
    }

    /// 停止当前生成
    func stopGenerating() {
        currentTask?.cancel()
        currentTask = nil
    }

    func sendMessage() async {
        guard !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard isKeyConfigured else {
            errorMessage = String(localized: "error.api_key_missing")
            return
        }
        // 不再预先拦截：watchOS 上 NWPathMonitor 会误报无网，
        // 直接发请求，真断网时由 catch 里的错误码判断

        let userMessage = inputText
        inputText = ""
        lastUserMessage = userMessage
        isLoading = true
        errorMessage = nil
        reasoningText = ""
        usageText = nil
        responseText = ""

        // 请求期间保活：垂腕/熄屏尽量让长请求跑完
        requestKeeper.start()

        do {
            // 上下文裁剪：只发送最近 N 条（0 = 不限）
            var historyToSend = conversationHistory
            if contextLimit > 0, historyToSend.count > contextLimit {
                historyToSend = Array(historyToSend.suffix(contextLimit))
            }

            let result = try await apiService.sendMessageStream(
                userMessage,
                messagesHistory: historyToSend,
                model: selectedModel,
                thinking: thinkingEffort,
                searchEnabled: searchEnabled,
                onDelta: { [weak self] partial in
                    guard let self = self else { return }
                    // 节流：50ms 最多刷新一次 UI，避免长回答逐字渲染拖垮帧率
                    let now = Date()
                    if now.timeIntervalSince(self.lastDeltaFlush) >= 0.05 {
                        self.responseText = partial
                        self.lastDeltaFlush = now
                    }
                },
                onReasoning: { [weak self] partial in
                    guard let self = self else { return }
                    let now = Date()
                    if now.timeIntervalSince(self.lastReasoningFlush) >= 0.05 {
                        self.reasoningText = partial
                        self.lastReasoningFlush = now
                    }
                }
            )

            conversationHistory.append(Message(role: "user", content: userMessage))
            // 空回答（如被内容过滤）不写入上下文与历史记录
            if !result.content.isEmpty {
                conversationHistory.append(Message(role: "assistant", content: result.content))
                if conversationHistory.count > Self.maxStoredHistory {
                    conversationHistory = Array(conversationHistory.suffix(Self.maxStoredHistory))
                }
                saveHistory()

                let record = HistoryRecord(question: userMessage,
                                           reasoning: result.reasoning,
                                           answer: result.content,
                                           model: selectedModel,
                                           thinking: thinkingEffort.rawValue,
                                           searched: result.usedSearch)
                historyRecords.insert(record, at: 0)
                if historyRecords.count > Self.maxRecords {
                    historyRecords = Array(historyRecords.prefix(Self.maxRecords))
                }
                saveRecords()
            }

            responseText = result.content
            reasoningText = result.reasoning
            if result.usedSearch {
                responseText += "\n\n🔍 " + String(localized: "note.searched")
            }
            if result.finishReason == "length" {
                responseText += "\n\n⚠️ " + String(localized: "note.truncated")
            } else if result.finishReason == "content_filter" && result.content.isEmpty {
                responseText = "⚠️ " + String(localized: "note.filtered")
            }

            if let usage = result.usage,
               let cost = CostEstimator.estimateCost(model: selectedModel, usage: usage) {
                // 先取本地化格式串再填参数，避免 String(localized:) 插值 key 匹配失败
                usageText = String(format: String(localized: "ui.usage"),
                                   usage.input_tokens,
                                   usage.output_tokens,
                                   String(format: "%.4f", cost))
            }
            WKInterfaceDevice.current().play(.success)
            isOffline = false
            isLoading = false
        } catch {
            let isCancelled = error is CancellationError || (error as? URLError)?.code == .cancelled
            if isCancelled {
                errorMessage = String(localized: "ui.stopped")
                WKInterfaceDevice.current().play(.stop)
            } else {
                // 真断网类错误 → 标记离线并给出离线提示；其余按普通失败处理
                let urlError = error as? URLError
                let isNetworkIssue = urlError.map {
                    [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains($0.code)
                } ?? false
                if isNetworkIssue {
                    isOffline = true
                    errorMessage = String(localized: "error.offline")
                } else {
                    isOffline = false
                    errorMessage = String(format: String(localized: "error.request_failed"),
                                          error.localizedDescription)
                }
                WKInterfaceDevice.current().play(.failure)
            }
            // 失败时把刚才的问题放回输入框，避免重新输入
            if inputText.isEmpty {
                inputText = userMessage
            }
            isLoading = false
        }

        requestKeeper.end()
    }

    /// 循环切换思考强度：关 → 低 → 高 → 最高 → 关
    func cycleThinkingEffort() {
        let all = ThinkingEffort.allCases
        let index = all.firstIndex(of: thinkingEffort) ?? 0
        thinkingEffort = all[(index + 1) % all.count]
    }

    /// 循环切换上下文长度：10 → 20 → 40 → 不限
    func cycleContextLimit() {
        let options = [10, 20, 40, 0]
        let index = options.firstIndex(of: contextLimit) ?? 1
        contextLimit = options[(index + 1) % options.count]
    }

    /// 循环切换界面语言：跟随系统 → 简体中文 → English
    func cycleLanguage() {
        let options = ["system", "zh-Hans", "en"]
        let index = options.firstIndex(of: languageOverride) ?? 0
        languageOverride = options[(index + 1) % options.count]
    }

    /// 删除单条历史记录
    func deleteHistoryRecord(_ id: UUID) {
        historyRecords.removeAll { $0.id == id }
        saveRecords()
    }

    /// 重置 API Key：清除钥匙串副本，重新从内置配置导入（如已配置）
    func resetAPIKey() {
        KeychainStore.clear()
        let derived = Self.deriveKey()
        apiService = DeepSeekAPIService(apiKey: derived.key)
        isKeyConfigured = derived.source == .keychain
        keySource = derived.source
        errorMessage = isKeyConfigured ? nil : String(localized: "error.api_key_missing")
    }

    /// 清空对话与历史数据（不修改任何设置：模型、思考档位、搜索、上下文长度、
    /// 语言和 API Key 均保持不变）
    func clearAllData() {
        currentTask?.cancel()
        currentTask = nil
        clearConversation()
        clearHistory()
    }

    func clearConversation() {
        conversationHistory.removeAll()
        responseText = ""
        reasoningText = ""
        usageText = nil
        errorMessage = nil
        lastUserMessage = nil
        Self.defaults.removeObject(forKey: Self.kHistory)
    }

    /// 清空历史记录（第二页的清空按钮）
    func clearHistory() {
        historyRecords.removeAll()
        Self.defaults.removeObject(forKey: Self.kRecords)
    }

    private func saveHistory() {
        if let data = try? JSONEncoder().encode(conversationHistory) {
            Self.defaults.set(data, forKey: Self.kHistory)
        }
    }

    private func saveRecords() {
        if let data = try? JSONEncoder().encode(historyRecords) {
            Self.defaults.set(data, forKey: Self.kRecords)
        }
    }
}
