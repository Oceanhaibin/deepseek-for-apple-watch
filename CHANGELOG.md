# Changelog

本文件记录 DeepSeek for Apple Watch 的重要变更。版本号遵循语义化版本，日期使用 yyyy-MM-dd。

## [1.0.0] - 2026-12-26

首个公开版本。

### 新增

- 原生 watchOS 客户端：Responses API、SSE 流式输出、停止生成与触觉反馈。
- 模型切换：`deepseek-v4-pro` / `deepseek-flash`。
- 思考模式四档（关 / 低 / 高 / 最高）、思考过程实时显示与展开。
- 服务端联网搜索（`deepseek-flash` 使用 `deepseek_web_search`，`deepseek-v4-pro` 使用 `web_search`）、Markdown 渲染与表格。
- 历史记录、上下文长度、界面语言、API Key 状态与本地持久化。
- Token 用量与人民币费用估算（含缓存命中、高峰时段，并排除中国法定节假日）。
- 表盘复杂功能：圆形、边角、矩形、内联四种槽位。
- 真机演示 GIF/MP4、界面截图与完整项目文档。

### 修复

- 首次启动时，上下文长度默认值 20 被 `UserDefaults.integer(forKey:)` 的默认返回值误判为「不限」。
- 示例占位密钥被当成有效密钥写入钥匙串，导致替换新 key 重新构建后仍继续使用占位符。
- 补全「已停止生成」的中文 / 英文文案；表盘扩展增加中英文本地化。
- 修复 `deepseek-flash` 开启联网搜索时旧 `web_search` 工具被 API 忽略的问题，改为按模型选择联网工具。
- 费用估算的高峰时段排除中国法定节假日，内置国务院办公厅 2026、2027 年放假安排。

### 变更

- 移除 Xcode 工程中写死的个人 Development Team；真机运行由开发者选择自己的 Team。
- 重写 README，补充演示、架构、安全说明、已知限制与排错指引。
- 添加 MIT License、GitHub Actions watchOS 构建、Issue 与 PR 模板。
- 完善 `.gitignore`，覆盖密钥、签名材料、构建产物与编辑器目录。
