import SwiftUI
import WatchKit

struct ContentView: View {
    @StateObject private var viewModel = ChatViewModel()
    @FocusState private var isInputFocused: Bool
    /// 历史记录中已展开思考内容的记录 id
    @State private var expandedRecords: Set<UUID> = []
    /// 第一页思考过程是否已展开
    @State private var mainReasoningExpanded: Bool = false

    var body: some View {
        TabView {
            chatPage
            historyPage
            settingsPage
        }
        .tabViewStyle(.page)
    }

    /// 第一页：对话
    private var chatPage: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // 回答区域标题 + 清空按钮
                    HStack {
                        Text("ui.answer")
                            .font(.headline)
                            .foregroundColor(.blue)
                        if viewModel.isLoading {
                            ProgressView()
                                .scaleEffect(0.7)
                        }
                        Spacer()
                        Button {
                            viewModel.clearConversation()
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption2)
                        }
                        .buttonStyle(.plain)
                    }

                    // 加载状态提示 + 停止按钮
                    if viewModel.isLoading {
                        HStack {
                            Text(statusText)
                                .font(.caption)
                                .foregroundColor(.gray)
                            Spacer()
                            Button {
                                viewModel.stopGenerating()
                            } label: {
                                Label("ui.stop", systemImage: "stop.circle.fill")
                                    .font(.caption2)
                                    .foregroundColor(.red)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // 用户发送的内容（显示在回答区最顶上）
                    if let question = viewModel.lastUserMessage, !question.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("ui.you")
                                .font(.caption2)
                                .foregroundColor(.gray)
                            Text(question)
                                .font(.body)
                                .bold()
                                .foregroundColor(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    // 思考过程（思考模式开启时流式显示，默认三行可展开）
                    if !viewModel.reasoningText.isEmpty {
                        mainReasoningSection
                    }

                    // 回答内容（流式逐字显示，轻量 Markdown 渲染）
                    if viewModel.responseText.isEmpty {
                        if !viewModel.isLoading {
                            Text("ui.waiting")
                                .font(.body)
                                .foregroundColor(.secondary)
                        }
                    } else if viewModel.isLoading {
                        // 流式期间用纯文本渲染（避免每帧全文 Markdown 解析拖垮帧率），
                        // 完成后才切换为完整 Markdown/表格渲染
                        Text(viewModel.responseText)
                            .font(.body)
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        markdownContent(viewModel.responseText)
                            .font(.body)
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    // 用量与费用
                    if let usage = viewModel.usageText {
                        Text(usage)
                            .font(.caption2)
                            .foregroundColor(.gray)
                    }

                    Divider()

                    // 输入区域标题
                    Text("ui.input")
                        .font(.headline)
                        .foregroundColor(.green)

                    // 文本输入框
                    TextField("ui.input_placeholder", text: $viewModel.inputText, axis: .vertical)
                        .focused($isInputFocused)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .lineLimit(2...5)
                        .padding(8)
                        .background(Color.gray.opacity(0.15))
                        .cornerRadius(8)

                    // 模型选择：两个大按钮点选（比滑动选择器更适合小屏）
                    HStack(spacing: 8) {
                        modelButton("v4-pro", tag: "deepseek-v4-pro")
                        modelButton("v4-flash", tag: "deepseek-flash")
                    }

                    // 思考模式：整行点按循环档位
                    optionRow(Text("ui.thinking_mode"),
                              icon: "brain.head.profile",
                              value: thinkingEffortValue,
                              isOn: viewModel.thinkingEffort != .off) {
                        viewModel.cycleThinkingEffort()
                    }

                    // 联网搜索：整行点按切换
                    optionRow(Text("ui.web_search"),
                              icon: "magnifyingglass",
                              value: Text(viewModel.searchEnabled
                                          ? LocalizedStringKey("ui.on")
                                          : LocalizedStringKey("ui.off")),
                              isOn: viewModel.searchEnabled) {
                        viewModel.searchEnabled.toggle()
                    }

                    // 发送按钮
                    Button {
                        isInputFocused = false
                        viewModel.send()
                    } label: {
                        HStack {
                            Image(systemName: "paperplane.fill")
                            Text("ui.send")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(viewModel.inputText.isEmpty ? Color.gray : Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                    }
                    .disabled(viewModel.inputText.isEmpty || viewModel.isLoading || !viewModel.isKeyConfigured)
                    .buttonStyle(.plain)

                    // 无网络提示
                    if viewModel.isOffline {
                        Text("ui.offline")
                            .font(.caption)
                            .foregroundColor(.red)
                    }

                    // 错误提示
                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
            .navigationTitle("DeepSeek")
            .toolbar {
                if isInputFocused {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(String(localized: "ui.done")) {
                            isInputFocused = false
                        }
                    }
                }
            }
        }
    }

    /// 第二页：历史记录（新的在前）
    private var historyPage: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if viewModel.historyRecords.isEmpty {
                        Text("ui.no_history")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 16)
                    } else {
                        ForEach(viewModel.historyRecords) { record in
                            historyRecordRow(record)
                            Divider()
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
            .navigationTitle(String(localized: "ui.history_title"))
            .toolbar {
                if !viewModel.historyRecords.isEmpty {
                    ToolbarItem(placement: .cancellationAction) {
                        Button {
                            viewModel.clearHistory()
                            expandedRecords.removeAll()
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption2)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    /// 第三页：设置
    private var settingsPage: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // 上下文长度
                    settingRow(Text("ui.context_limit"),
                               icon: "text.bubble",
                               value: contextLimitValue) {
                        viewModel.cycleContextLimit()
                    }

                    // 界面语言
                    settingRow(Text("ui.language"),
                               icon: "globe",
                               value: languageValue) {
                        viewModel.cycleLanguage()
                    }

                    // API Key
                    settingRow(Text("ui.api_key"),
                               icon: "key",
                               value: keyValue) {
                        viewModel.resetAPIKey()
                    }

                    // 清空所有数据
                    Button {
                        viewModel.clearAllData()
                    } label: {
                        Label("ui.clear_all", systemImage: "trash")
                            .font(.caption)
                            .foregroundColor(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)

                    Text("ui.restart_hint")
                        .font(.caption2)
                        .foregroundColor(.gray)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
            .navigationTitle(String(localized: "ui.settings_title"))
        }
    }

    /// 设置行：整行可点，右侧显示当前值
    private func settingRow(_ title: Text,
                            icon: String,
                            value: Text,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Label {
                    title
                } icon: {
                    Image(systemName: icon)
                }
                .font(.caption)
                Spacer()
                value
                    .font(.caption2)
                    .foregroundColor(.blue)
                Image(systemName: "chevron.right")
                    .font(.system(size: 8))
                    .foregroundColor(.gray)
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// 历史记录条目：时间 + 配置元信息 + 问题 + 思考过程 + 回答 + 单条删除
    private func historyRecordRow(_ record: HistoryRecord) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(Self.historyDateFormatter.string(from: record.date))
                    .font(.caption2)
                    .foregroundColor(.gray)
                if let meta = historyMetaText(record) {
                    meta
                        .font(.caption2)
                        .foregroundColor(.blue)
                }
                Spacer()
                Button {
                    viewModel.deleteHistoryRecord(record.id)
                    expandedRecords.remove(record.id)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption2)
                        .foregroundColor(.gray)
                }
                .buttonStyle(.plain)
            }
            Text(record.question)
                .font(.caption)
                .bold()
                .frame(maxWidth: .infinity, alignment: .leading)
            if !record.reasoning.isEmpty {
                reasoningSection(record)
            }
            markdownContent(record.answer)
                .font(.caption)
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 第一页的思考过程：默认三行，超过三行显示"点按以展开"
    private var mainReasoningSection: some View {
        // 流式期间不测量（逐帧 boundingRect 太贵），完成后测量一次决定是否显示展开提示
        let isTruncated = !mainReasoningExpanded && !viewModel.isLoading && isTextTruncated(viewModel.reasoningText, lineLimit: 3)

        return VStack(alignment: .leading, spacing: 2) {
            Text("ui.reasoning_label")
                .font(.caption)
                .bold()
                .foregroundColor(.gray)
            Text(viewModel.reasoningText)
                .font(.caption2)
                .italic()
                .foregroundColor(.gray)
                .lineLimit(mainReasoningExpanded ? nil : 3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if isTruncated || mainReasoningExpanded {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        mainReasoningExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 2) {
                        Text(mainReasoningExpanded
                             ? LocalizedStringKey("ui.collapse")
                             : LocalizedStringKey("ui.expand"))
                        Image(systemName: mainReasoningExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 8))
                    }
                    .font(.caption2)
                    .foregroundColor(.blue)
                }
                .buttonStyle(.plain)
            }
        }
        .onChange(of: viewModel.reasoningText) { _, newValue in
            // 新一轮消息开始时思考过程被清空，自动收起展开状态
            if newValue.isEmpty {
                mainReasoningExpanded = false
            }
        }
    }

    /// 思考内容：默认两行，超过两行时第三行显示"点按以展开"，点按后展开全文
    private func reasoningSection(_ record: HistoryRecord) -> some View {
        let isExpanded = expandedRecords.contains(record.id)
        let isTruncated = !isExpanded && isTextTruncated(record.reasoning, lineLimit: 2)

        return VStack(alignment: .leading, spacing: 2) {
            Text(record.reasoning)
                .font(.caption2)
                .italic()
                .foregroundColor(.gray)
                .lineLimit(isExpanded ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if isTruncated || isExpanded {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        if isExpanded {
                            expandedRecords.remove(record.id)
                        } else {
                            expandedRecords.insert(record.id)
                        }
                    }
                } label: {
                    HStack(spacing: 2) {
                        Text(isExpanded
                             ? LocalizedStringKey("ui.collapse")
                             : LocalizedStringKey("ui.expand"))
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 8))
                    }
                    .font(.caption2)
                    .foregroundColor(.blue)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// 判断文本是否超过指定行数（始终按屏幕宽度用文本测量，字符数快捷判断对中文会误判）
    private func isTextTruncated(_ text: String, lineLimit: Int) -> Bool {
        let base = UIFont.preferredFont(forTextStyle: .caption2)
        let font = UIFont(descriptor: base.fontDescriptor.withSymbolicTraits(.traitItalic) ?? base.fontDescriptor,
                          size: 0)
        let width = WKInterfaceDevice.current().screenBounds.width - 16
        let rect = (text as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font],
            context: nil)
        let lineCount = Int(ceil(rect.height / font.lineHeight))
        return lineCount > lineLimit
    }

    /// 加载中的状态提示文案
    private var statusText: String {
        if viewModel.searchEnabled {
            return String(localized: "ui.status_searching")
        }
        if viewModel.thinkingEffort != .off {
            return String(localized: "ui.status_thinking")
        }
        return String(localized: "ui.status_generating")
    }

    /// 模型按钮：选中态高亮，整块可点
    private func modelButton(_ title: String, tag: String) -> some View {
        let isSelected = viewModel.selectedModel == tag
        return Button {
            viewModel.selectedModel = tag
        } label: {
            Text(title)
                .font(.caption)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(isSelected ? Color.blue : Color.gray.opacity(0.25))
                .foregroundColor(isSelected ? .white : .primary)
                .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }

    /// 思考档位的显示文案（字面量形式，便于 Xcode 字符串目录识别引用）
    private var thinkingEffortValue: Text {
        thinkingLabel(viewModel.thinkingEffort)
    }

    /// 思考档位的本地化文案（字面量形式，便于 Xcode 字符串目录识别引用）
    private func thinkingLabel(_ effort: ThinkingEffort) -> Text {
        switch effort {
        case .off: return Text("thinking.off")
        case .low: return Text("thinking.low")
        case .high: return Text("thinking.high")
        case .max: return Text("thinking.max")
        }
    }

    /// 历史记录配置元信息：模型 · 思考档位 · 🔍（无元信息时返回 nil）
    private func historyMetaText(_ record: HistoryRecord) -> Text? {
        var parts: [Text] = []
        if let model = record.model {
            // 兼容新旧 ID：deepseek-flash / 旧 deepseek-v4-flash 都显示为 v4-flash
            parts.append(Text(verbatim: model.contains("flash") ? "v4-flash" : "v4-pro"))
        }
        if let raw = record.thinking,
           let effort = ThinkingEffort(rawValue: raw),
           effort != .off {
            parts.append(thinkingLabel(effort))
        }
        if record.searched == true {
            parts.append(Text(verbatim: "🔍"))
        }
        guard let first = parts.first else { return nil }
        return parts.dropFirst().reduce(first) { Text("\($0) · \($1)") }
    }

    /// 上下文长度的当前值文案
    private var contextLimitValue: Text {
        switch viewModel.contextLimit {
        case 10: return Text("ui.context_10")
        case 20: return Text("ui.context_20")
        case 40: return Text("ui.context_40")
        default: return Text("ui.context_unlimited")
        }
    }

    /// 界面语言的当前值文案
    private var languageValue: Text {
        switch viewModel.languageOverride {
        case "zh-Hans": return Text("ui.language_zh")
        case "en": return Text("ui.language_en")
        default: return Text("ui.language_system")
        }
    }

    /// API Key 存放状态文案
    private var keyValue: Text {
        switch viewModel.keySource {
        case .keychain: return Text("ui.key_saved")
        case .none: return Text("ui.key_missing")
        }
    }

    /// 选项行：整行可点，右侧显示状态值 + 打勾
    private func optionRow(_ title: Text,
                           icon: String,
                           value: Text,
                           isOn: Bool,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Label {
                    title
                } icon: {
                    Image(systemName: icon)
                }
                .font(.caption)
                Spacer()
                value
                    .font(.caption2)
                    .foregroundColor(isOn ? .blue : .gray)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isOn ? .blue : .gray)
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// 历史记录时间格式：如 30/12/2026,18:00
    private static let historyDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "dd/MM/yyyy,HH:mm"
        return formatter
    }()

    /// 渲染 Markdown 全文：普通文本用内联样式，表格块渲染成网格
    @ViewBuilder
    private func markdownContent(_ source: String) -> some View {
        let segments = parseMarkdownSegments(source)
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                switch segment {
                case .text(let text):
                    renderMarkdown(text)
                case .table(let table):
                    markdownTableView(table)
                }
            }
        }
    }

    /// Markdown 表格渲染：Grid + 行分隔线 + 浅底卡片，表头加粗
    private func markdownTableView(_ table: MarkdownTable) -> some View {
        let allRows = [table.header] + table.rows
        return Grid(horizontalSpacing: 4, verticalSpacing: 2) {
            ForEach(Array(allRows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    Divider()
                }
                GridRow {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                        // 单元格同样走内联 Markdown 渲染（加粗/斜体/代码/链接）
                        renderMarkdown(cell)
                            .font(.caption2)
                            .bold(index == 0)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(6)
        .background(Color.gray.opacity(0.08))
        .cornerRadius(6)
    }

    /// 轻量 Markdown 渲染：加粗/斜体/代码/链接；列表符号转圆点；去掉标题 #
    private func renderMarkdown(_ source: String) -> Text {
        let preprocessed = source
            .replacingOccurrences(of: "(?m)^#{1,6} ", with: "", options: .regularExpression)
            .replacingOccurrences(of: "(?m)^[-*] ", with: "• ", options: .regularExpression)
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        if let attributed = try? AttributedString(markdown: preprocessed, options: options) {
            return Text(attributed)
        }
        return Text(source)
    }
}
