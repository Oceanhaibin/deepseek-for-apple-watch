//
//  DeepSeekAPI.swift
//  DeepSeek for Apple Watch
//
//  Created by 张海滨 on 23/4/2026.
//
//  使用 DeepSeek Responses API（https://api.deepseek.com/responses）：
//  - 流式 SSE 输出（stream: true），逐字回调
//  - 思考模式通过 reasoning.effort 控制（none/low/high/max）
//  - 联网搜索由服务端执行：deepseek-flash 使用 deepseek_web_search，deepseek-v4-pro 使用 web_search
//

import Foundation

// MARK: - 会话消息
nonisolated struct Message: Codable {
    let role: String
    let content: String
}

// MARK: - 思考强度
nonisolated enum ThinkingEffort: String, CaseIterable, Codable {
    case off, low, high, max

    /// Responses API 的 reasoning.effort 参数值
    var apiValue: String {
        switch self {
        case .off: return "none"
        case .low: return "low"
        case .high: return "high"
        case .max: return "max"
        }
    }
}

// MARK: - 请求模型（Responses API）
nonisolated struct ResponsesRequest: Encodable {
    let model: String
    let input: [Message]
    let stream: Bool
    let max_output_tokens: Int
    let reasoning: ReasoningConfig
    let tools: [WebSearchTool]?

    init(model: String = "deepseek-v4-pro",
         input: [Message],
         maxOutputTokens: Int = 2000,
         thinking: ThinkingEffort = .off,
         searchEnabled: Bool = false,
         stream: Bool = false) {
        self.model = model
        self.input = input
        self.stream = stream
        self.max_output_tokens = maxOutputTokens
        self.reasoning = ReasoningConfig(effort: thinking.apiValue)
        // 官方联网工具指南推荐 deepseek-flash 使用 deepseek_web_search；
        // Responses API 的传统 web_search 则仍由 deepseek-v4-pro 支持。
        let searchToolType = model.contains("flash") ? "deepseek_web_search" : "web_search"
        self.tools = searchEnabled ? [WebSearchTool(type: searchToolType)] : nil
    }
}

/// 思考模式配置
nonisolated struct ReasoningConfig: Encodable {
    let effort: String
}

/// 服务端内置工具（联网搜索）
nonisolated struct WebSearchTool: Encodable {
    let type: String
}

// MARK: - 响应模型（Responses API）
nonisolated struct ResponsesResponse: Decodable {
    let status: String
    let error: ResponseErrorBody?
    let incomplete_details: IncompleteDetails?
    let output: [OutputItem]
    let usage: TokenUsage?

    struct ResponseErrorBody: Decodable {
        let code: String?
        let message: String?
    }

    struct IncompleteDetails: Decodable {
        let reason: String?
    }

    struct OutputItem: Decodable {
        let type: String
        let role: String?
        let content: [ContentPart]?
    }

    struct ContentPart: Decodable {
        let type: String?
        let text: String?
    }
}

/// Token 用量统计
nonisolated struct TokenUsage: Decodable {
    let input_tokens: Int
    let output_tokens: Int
    let total_tokens: Int
    let input_tokens_details: InputDetails?
    let output_tokens_details: OutputDetails?

    struct InputDetails: Decodable {
        let cached_tokens: Int?
    }

    struct OutputDetails: Decodable {
        let reasoning_tokens: Int?
    }
}

/// 流式 SSE 事件数据
nonisolated struct StreamEventData: Decodable {
    let type: String?
    let delta: String?
    let response: ResponsesResponse?
}

/// DeepSeek 错误响应结构：{"error": {"message": ..., "type": ..., "code": ...}}
nonisolated struct APIErrorResponse: Decodable {
    struct Body: Decodable {
        let message: String?
        let type: String?
        let code: String?
    }
    let error: Body
}

/// 一次成功请求的结果
nonisolated struct ChatResult {
    let content: String
    /// 思考过程（thinking 模式下的推理文本，可能为空）
    let reasoning: String
    /// "length"：因 max_output_tokens 截断；"content_filter"：被内容安全策略过滤
    let finishReason: String?
    /// 本轮是否执行了服务端联网搜索
    let usedSearch: Bool
    /// Token 用量（用于显示与费用估算）
    let usage: TokenUsage?
}

// MARK: - API Error
nonisolated enum DeepSeekAPIError: LocalizedError {
    case server(statusCode: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .server(let statusCode, let message):
            switch statusCode {
            case 401:
                return String(localized: "error.api_key_invalid")
            case 402:
                return String(localized: "error.insufficient_balance")
            case 429:
                return String(localized: "error.rate_limited")
            case let code where (500...599).contains(code):
                return String(localized: "error.server_unavailable")
            default:
                return message.isEmpty
                    ? String(format: String(localized: "error.server_status"), statusCode)
                    : message
            }
        }
    }
}

// MARK: - API Service
/// 纯网络层：整个类 nonisolated，SSE 解析不占用主线程
nonisolated class DeepSeekAPIService {
    private let apiKey: String
    private let baseURL = "https://api.deepseek.com/responses"

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    /// 流式请求：逐字返回回答。
    /// - Parameters:
    ///   - onDelta: 回答内容每更新一次回调一次（参数为完整回答文本）
    ///   - onReasoning: 思考过程每更新一次回调一次（参数为完整推理文本）
    func sendMessageStream(_ userMessage: String,
                                       messagesHistory: [Message],
                                       model: String = "deepseek-v4-pro",
                                       thinking: ThinkingEffort = .off,
                                       searchEnabled: Bool = false,
                                       onDelta: @escaping @MainActor (String) -> Void,
                                       onReasoning: @escaping @MainActor (String) -> Void) async throws -> ChatResult {
        var messages = messagesHistory
        messages.append(Message(role: "user", content: userMessage))

        // 思考模式或联网搜索会生成更多 token 且更慢，放宽上限和超时
        let heavy = thinking != .off || searchEnabled
        let requestBody = ResponsesRequest(
            model: model,
            input: messages,
            maxOutputTokens: heavy ? 8000 : 2000,
            thinking: thinking,
            searchEnabled: searchEnabled,
            stream: true
        )

        guard let url = URL(string: baseURL) else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = heavy ? 180 : 90
        request.httpBody = try JSONEncoder().encode(requestBody)

        let (bytes, response) = try await URLSession.shared.bytes(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            // 非 2xx：把剩余数据读出来作为错误响应体
            var data = Data()
            for try await byte in bytes {
                data.append(byte)
            }
            let message = (try? JSONDecoder().decode(APIErrorResponse.self, from: data))?.error.message ?? ""
            throw DeepSeekAPIError.server(statusCode: httpResponse.statusCode, message: message)
        }

        var answer = ""
        var reasoning = ""
        var usedSearch = false
        var finalUsage: TokenUsage? = nil
        var finalStatus = "completed"
        var finalErrorMessage: String? = nil
        var incompleteReason: String? = nil

        // 逐行解析 SSE：event: 类型 + data: JSON
        var currentEvent = ""
        for try await line in bytes.lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("event:") {
                currentEvent = String(trimmed.dropFirst("event:".count))
                    .trimmingCharacters(in: .whitespaces)
                continue
            }
            guard trimmed.hasPrefix("data:"), trimmed.count > "data:".count else { continue }
            let payload = String(trimmed.dropFirst("data:".count))
                .trimmingCharacters(in: .whitespaces)
            guard !payload.isEmpty, let data = payload.data(using: .utf8),
                  let decoded = try? JSONDecoder().decode(StreamEventData.self, from: data) else {
                continue
            }
            // 优先使用 event 头，缺省时用 data 里的 type 字段
            let eventType = currentEvent.isEmpty ? (decoded.type ?? "") : currentEvent

            switch eventType {
            case "response.output_text.delta":
                if let delta = decoded.delta {
                    answer += delta
                    await onDelta(answer)
                }
            case "response.reasoning_text.delta":
                if let delta = decoded.delta {
                    reasoning += delta
                    await onReasoning(reasoning)
                }
            case "response.web_search_call.in_progress",
                 "response.web_search_call.searching",
                 "response.web_search_call.completed":
                usedSearch = true
            case "response.completed", "response.incomplete", "response.failed":
                if let full = decoded.response {
                    finalUsage = full.usage
                    finalStatus = full.status
                    finalErrorMessage = full.error?.message
                    incompleteReason = full.incomplete_details?.reason
                    if full.output.contains(where: { $0.type == "web_search_call" }) {
                        usedSearch = true
                    }
                }
            default:
                break
            }
        }

        if finalStatus == "failed" {
            throw DeepSeekAPIError.server(statusCode: 500,
                                          message: finalErrorMessage ?? String(localized: "error.model_failed"))
        }

        var finishReason: String? = nil
        if finalStatus == "incomplete" {
            finishReason = (incompleteReason == "content_filter") ? "content_filter" : "length"
        }

        // 什么都没收到（没有 delta、没有最终响应）视为解析失败
        if answer.isEmpty && reasoning.isEmpty && finalUsage == nil && !usedSearch {
            throw URLError(.cannotParseResponse)
        }

        return ChatResult(content: answer,
                          reasoning: reasoning,
                          finishReason: finishReason,
                          usedSearch: usedSearch,
                          usage: finalUsage)
    }
}
