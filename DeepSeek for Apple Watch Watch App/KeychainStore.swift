//
//  KeychainStore.swift
//  DeepSeek for Apple Watch
//
//  Created by 张海滨 on 23/4/2026.
//
//  API Key 的钥匙串存储：首次启动时把 Info.plist 里的 key 存入钥匙串，
//  之后只从钥匙串读取，降低 key 暴露在二进制明文中的风险。
//

import Foundation
import Security

enum KeychainStore {
    private static let service = "com.ocean.DeepSeekWatch"
    private static let account = "deepseekApiKey"

    static func save(_ key: String) {
        guard !key.isEmpty else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        var attrs = query
        attrs[kSecValueData as String] = Data(key.utf8)
        SecItemAdd(attrs as CFDictionary, nil)
    }

    static func load() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func clear() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
