# DeepSeek for Apple Watch

<p align="center">
  <img src="docs/media/screenshot-chat.png" width="205" alt="对话页">
  <img src="docs/media/screenshot-history.png" width="205" alt="历史记录页">
  <img src="docs/media/screenshot-settings.png" width="205" alt="设置页">
</p>
<p align="center"><sub>对话 · 历史记录 · 设置（截图使用示例数据）</sub></p>

在 Apple Watch 上使用 DeepSeek 的原生 watchOS 客户端：流式对话、深度思考、联网搜索、历史记录与表盘复杂功能。

<p align="center">
  <img src="https://img.shields.io/badge/watchOS-26.4%2B-000000" alt="watchOS 26.4+">
  <img src="https://img.shields.io/badge/Swift-5.0-F05138" alt="Swift 5.0">
  <img src="https://img.shields.io/badge/Xcode-26.6%2B-1575F9" alt="Xcode 26.6+">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-2ea44f" alt="MIT License"></a>
</p>

> [!NOTE]
> 这是一个个人自用的**非官方**项目，与 DeepSeek、Apple 均无关联，也不代表其认可。不需要 iPhone 伴侣 App，也不上架 App Store。

## 真机演示

<p align="center">
  <a href="docs/media/demo.mp4" title="播放真机演示">
    <img src="docs/media/demo.gif" width="300" alt="Apple Watch 上的 DeepSeek 对话、搜索、回答与历史记录演示">
  </a>
</p>
<p align="center"><sub>Apple Watch Ultra 3 真机录屏 · <a href="docs/media/demo.mp4">播放演示视频</a></sub></p>

## 功能特性

- **流式对话**：Responses API + SSE 逐字输出；可随时停止，完成/失败/停止都有触觉反馈。
- **模型切换**：`deepseek-v4-pro`（更强）与 `deepseek-flash`（DeepSeek-V4.1-Flash，更快更省）。
- **深度思考**：四档 `reasoning.effort`（关 / 低 / 高 / 最高），思考过程实时显示、可展开全文。
- **联网搜索**：按模型使用官方服务端工具——`deepseek-flash` 使用 `deepseek_web_search`（支持思考模式下的深度思考搜索），`deepseek-v4-pro` 使用仍被支持的 `web_search`；本轮触发时在回答末尾标注「已联网搜索」。
- **Markdown**：加粗、斜体、行内代码、链接与表格；流式期间先用纯文本渲染，完成后排版。
- **历史记录**：时间、当轮模型、思考档位、是否搜索、问题、可展开的思考过程和回答；支持单条删除与清空，最多保留 100 条。
- **上下文管理**：10 / 20 / 40 条 / 不限，默认 20 条；发给 API 前按条数裁剪。
- **用量与费用**：显示本轮 input/output tokens，并按官方人民币定价估算费用（区分缓存命中、缓存未命中、输出与高峰时段；高峰不含中国法定节假日）。
- **界面语言**：主 App 支持跟随系统 / 简体中文 / English（修改后重启生效）；表盘扩展跟随系统语言。
- **表盘复杂功能**：圆形、边角、矩形、内联四种 WidgetKit 槽位，点按快速进入对话。
- **本地持久化**：会话、历史与设置使用 `UserDefaults`，API Key 使用钥匙串；重启后恢复。
- **长请求保活**：请求期间使用 `WKExtendedRuntimeSession`，尽量降低垂腕/熄屏导致的中断概率。

## 环境要求

- macOS，Xcode **26.6 或更高版本**（watchOS 26.4 SDK）
- Apple Watch（watchOS 26.4+）或 watchOS 模拟器
- [DeepSeek 平台](https://platform.deepseek.com)账号与 API Key

> 项目面向 Xcode 26.6 / watchOS 26.4；GitHub Actions 使用 `macos-26`（Xcode 26.6）执行构建。本地也已用 Xcode 27.3 的 watchOS 模拟器 SDK 验证通过。

## 快速开始

```bash
# 1. 复制密钥配置模板
cp Secrets.xcconfig.example Secrets.xcconfig

# 2. 编辑 Secrets.xcconfig，填入自己的 key
#    DEEPSEEK_API_KEY = sk-你的key
#    注意：值不要加引号，否则会被当成密钥的一部分并导致 401

# 3. 打开工程
open "DeepSeek for Apple Watch.xcodeproj"
```

然后在 Xcode 中：

1. 选择 Scheme **`DeepSeek for Apple Watch Watch App`**。
2. 如运行到真机，在 target 的 **Signing & Capabilities** 中选择自己的 Team；必要时把 Bundle Identifier 换成自己的唯一反向域名（修改不必提交）。
3. 目标设备选择已配对的 Apple Watch 或 watchOS 模拟器，然后 Run。
4. 真机首次运行需在手表上「设置 → 通用 → 开发者」信任开发者证书。
5. 首次启动时，`Secrets.xcconfig` 里的 key 会写入钥匙串；之后只从钥匙串读取。**更新 key 并重新构建后，请在 App「设置」里点一下 API Key 这一行**，用新构建里的值替换旧钥匙串副本。

### 添加表盘复杂功能

长按表盘 → 编辑 → 选择一个复杂功能槽位（圆形 / 边角 / 矩形 / 内联均支持）→ 找到 **DeepSeek**。点按即可直接打开对话。

## 常见问题

- **`Unable to open base configuration reference file .../Secrets.xcconfig`**：没有创建 `Secrets.xcconfig`。按「快速开始」复制模板并填入 key。
- **401 / API Key 无效**：检查 key 是否有效、`Secrets.xcconfig` 中的值是否带了引号；重新构建后在 App「设置」里点 API Key 行重置钥匙串副本。
- **「API Key 未配置」**：同上，确认仓库根目录存在 `Secrets.xcconfig` 且不是示例占位符，然后重新构建。
- **真机无法安装**：确认已选择自己的 Team 和可用的手表设备，并已信任开发者证书。
- **表盘找不到 DeepSeek**：确认 Widgets 扩展随主 App 一起安装；在表盘编辑页面选择复杂功能槽位后查找 DeepSeek。

## 工程结构

```text
.
├── .github/                                # CI、Issue 与 PR 模板
├── docs/media/                             # 真机演示 GIF/MP4 与界面截图
├── DeepSeek for Apple Watch.xcodeproj/     # Xcode 工程（含共享 Scheme）
├── DeepSeek for Apple Watch Watch App/     # 手表 App 主 target
│   ├── DeepSeek_for_Apple_WatchApp.swift   # @main 入口
│   ├── ContentView.swift                   # 对话 / 历史 / 设置三页 UI
│   ├── ChatViewModel.swift                 # 状态、持久化、流式节流、历史记录
│   ├── DeepSeekAPI.swift                   # Responses API 请求编码与 SSE 解析
│   ├── MarkdownTable.swift                 # Markdown 表格解析
│   ├── UsageCost.swift                     # 人民币费用估算与峰谷判定
│   ├── KeychainStore.swift                 # API Key 钥匙串存取
│   ├── RequestKeeper.swift                 # WKExtendedRuntimeSession 保活
│   ├── Localizable.xcstrings               # 中/英文本地化
│   └── Assets.xcassets/                    # App 图标与强调色
├── DeepSeek for Apple Watch Widgets/       # 表盘复杂功能扩展
│   ├── DeepSeekWidgets.swift
│   └── Localizable.xcstrings
├── DeepSeek-for-Apple-Watch-Watch-App-Info.plist
├── DeepSeek-for-Apple-Watch-Widgets-Info.plist
├── Secrets.xcconfig.example                # 密钥模板（复制为 Secrets.xcconfig）
├── CHANGELOG.md
├── CONTRIBUTING.md
├── SECURITY.md
└── LICENSE
```

## 架构与实现

```mermaid
flowchart LR
    UI[SwiftUI 页面] --> VM[ChatViewModel]
    VM --> API[DeepSeekAPIService]
    API <-->|Responses API / SSE| DS[(api.deepseek.com)]
    VM --> UD[(UserDefaults)]
    VM --> KC[(Keychain)]
    VM --> RT[WKExtendedRuntimeSession]
```

- **接口**：`POST https://api.deepseek.com/responses`，`stream: true` 返回语义化 SSE 事件；思考内容来自 `response.reasoning_text.delta`。
- **并发与性能**：网络与数据模型层标注 `nonisolated`，SSE 解析不占主线程；界面更新节流到 50ms；流式期间只渲染纯文本，完成后解析 Markdown/表格。
- **长回答取舍**：聊天页关闭自动滚动。长回答生成时，自动滚动会让「停止」按钮移出可点击区域而难以按下；因此改为手动滚动，保证随时可以停止。
- **断网判断**：不使用在 watchOS 上容易误报的 `NWPathMonitor`，而是根据真实请求的错误码判断，并显示离线提示。
- **上下文存储**：本地最多保留 200 条会话消息、100 条历史记录；可发送的上下文按设置裁剪（默认 20 条）。
- **费用**：按官方人民币定价区分缓存命中 / 未命中 / 输出；高峰时段（北京时间周一至周五 09:00–12:00、14:00–18:00，不含中国法定节假日）按双倍估算。中国放假日内置国务院办公厅 2026、2027 年安排，后续年份需更新。实际扣费以 DeepSeek 账单为准。

## 数据与隐私

- 对话内容仅发送至 DeepSeek 官方 API（`api.deepseek.com`）；项目不包含分析、统计或第三方服务。
- 会话、历史与设置保存在本机 `UserDefaults`；API Key 保存在钥匙串；不做云同步。
- `Secrets.xcconfig` 已被 `.gitignore` 忽略，不应进入版本库。
- **构建产物并不等于密钥保险箱**：注入的 key 仍会作为 `Info.plist` 的值打包进 App。请勿分发包含真实 key 的 `.app`、`.ipa` 或 `.xcarchive`。

## 已知限制

- 上下文只按消息条数裁剪，不按 token 数精确控制；长对话较早的内容不会参与推理。
- watchOS 在垂腕/熄屏时仍可能挂起进程；扩展运行时间只是降低概率，极长任务仍可能中断。已生成的回答会保留在历史记录中。
- 表盘复杂功能是静态入口，不显示实时对话内容。
- 仅有 watchOS App，没有 iPhone 伴侣端。
- 联网搜索返回的引用来源目前未在 App 界面中展示，只显示回答正文。
- 中国法定节假日表目前覆盖 2026、2027 年；其他年份按普通周一至周五估算。
- 本项目为个人自用，不提供 App Store 安装包或长期支持承诺。
- 模型 ID 与费用可能随 DeepSeek 官方调整而变化；以官方文档与实际账单为准。

## 参考文档

- [Responses API 参考](https://api-docs.deepseek.com/api/create-response)
- [Responses API 指南（SSE 事件表）](https://api-docs.deepseek.com/guides/responses_api)
- [模型与价格](https://api-docs.deepseek.com/zh-cn/quick_start/pricing)
- [思考模式](https://api-docs.deepseek.com/zh-cn/guides/thinking_mode)
- [联网工具（deepseek_web_search，官方建议使用 deepseek-flash）](https://api-docs.deepseek.com/zh-cn/guides/web_tools/)
- [国务院办公厅 2026 年部分节假日安排](https://www.gov.cn/zhengce/zhengceku/202511/content_7047091.htm)
- [国务院办公厅 2027 年部分节假日安排](https://www.gov.cn/zhengce/content/202611/content_7085101.htm)

## 参与贡献

欢迎提交 Issue 和 Pull Request。提交前请阅读 [CONTRIBUTING.md](CONTRIBUTING.md)；安全问题请阅读 [SECURITY.md](SECURITY.md)，不要在公开 Issue 中粘贴 API Key 或完整对话内容。

## 许可证与声明

原创代码与文档使用 [MIT License](LICENSE) 发布。

- DeepSeek 的名称、标识与图标归其权利人所有；本项目与 DeepSeek 官方无关，也未获得其背书。App 图标仅用于标识所调用的服务。上述第三方名称与图标不在本项目的 MIT 许可范围内。
- Apple、Apple Watch 是 Apple Inc. 的商标；本项目同样与 Apple 无关联。
- 仓库中的界面截图和录屏使用示例数据，不含真实 API Key。
