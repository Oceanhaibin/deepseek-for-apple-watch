# 参与贡献

感谢你愿意改进 DeepSeek for Apple Watch。Issue 和 Pull Request 都欢迎，提交前请先看下面的约定。

## 开发环境

- Xcode 26.6 或更高版本，watchOS 26.4 SDK
- 在仓库根目录准备本地密钥文件：

```bash
cp Secrets.xcconfig.example Secrets.xcconfig
# 编辑 Secrets.xcconfig，填入自己的 DeepSeek API key
```

- 真机运行时在 Xcode 的 Signing & Capabilities 中选择自己的 Team。
- 不要提交 `Secrets.xcconfig`、真实 API Key、签名证书或个人构建产物。

## 构建与验证

在命令行构建（第一次需要先创建 `Secrets.xcconfig`）：

```bash
xcodebuild \
  -project "DeepSeek for Apple Watch.xcodeproj" \
  -scheme "DeepSeek for Apple Watch Watch App" \
  -configuration Debug \
  -destination "generic/platform=watchOS Simulator" \
  CODE_SIGNING_ALLOWED=NO \
  build
```

涉及 UI 的改动请在 watchOS 模拟器或真机上验证，并在 PR 中附截图/录屏。涉及 API、计费或上下文的改动请说明验证方法。

## 代码约定

- 保持项目现有的并发模型：网络层使用 `nonisolated`，界面状态在 MainActor 上更新，不要在主线程解析 SSE。
- 新增界面文案时，同步更新 `Localizable.xcstrings` 中的简体中文与英文。
- 文件使用 LF 换行、UTF-8 编码；不要提交 `xcuserdata`、DerivedData 或 `.DS_Store`。
- PR 尽量聚焦单一主题，避免混入大面积格式化或无关注释。
- 修改模型 ID 或费用估算时，请附上官方文档或说明来源。

## PR 检查清单

- [ ] 已运行或说明无法运行本地构建的原因
- [ ] 没有提交 `Secrets.xcconfig`、API Key、截图中的密钥或完整私人对话
- [ ] 若修改界面，已附验证截图/录屏
- [ ] 若修改本地化、模型或计费，已同步更新相关文档

## 沟通语言

Issue 和 PR 可以使用中文或英文。这个项目由个人维护，回复和合并会尽力而为，但没有 SLA 承诺。
