# 安全策略

## 报告安全问题

请不要在公开 Issue 中粘贴 API Key、完整对话、已签名的构建产物或其他敏感信息。

如果仓库已启用 GitHub 的私密漏洞报告，请通过仓库的 **Security → Report a vulnerability** 私下联系维护者；否则请先通过 GitHub 上的维护者资料私下联系，再提供细节。

## 密钥与构建产物

- 真实 API Key 只应写在本地 `Secrets.xcconfig` 中；该文件已被 `.gitignore` 忽略。
- 如果不慎泄露了 key，请立即到 DeepSeek 平台吊销并重新生成，不要只依赖删除提交。
- 请不要在 Issue、PR、截图或日志中包含真实 API Key。
- 注入的 key 仍会进入构建产物的 `Info.plist`，因此不要分享包含真实 key 的 `.app`、`.ipa` 或 `.xcarchive`。

## 应用的安全模型

- 对话只发送至 DeepSeek 官方 API（`api.deepseek.com`）；项目不接入统计、广告或第三方服务。
- 会话与历史记录保存在本机 `UserDefaults`，未加密；API Key 保存在系统钥匙串。
- 项目不提供云同步、用户账号或服务端组件。

## 支持的版本

目前支持 1.0.x 版本。修复发布后会在此更新。
