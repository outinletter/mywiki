import Foundation
import Security

/// API 키는 Keychain에만 저장한다. 앱과 공유 확장이 함께 읽도록 App Group을 접근 그룹으로 쓴다.
enum Keychain {
    private static let service = "com.addvalue.mywiki"
    private static let accessGroup = SharedStore.appGroup

    static func get(_ account: String) -> String? {
        if let v = read(account, group: accessGroup) { return v }
        // 이전 버전(그룹 없이 저장)에서 옮겨오기
        if let legacy = read(account, group: nil) {
            set(legacy, for: account)
            return legacy
        }
        return nil
    }

    static func set(_ value: String, for account: String) {
        for group in [accessGroup, nil] as [String?] {
            SecItemDelete(baseQuery(account, group: group) as CFDictionary)
        }
        guard !value.isEmpty else { return }
        var add = baseQuery(account, group: accessGroup)
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    private static func read(_ account: String, group: String?) -> String? {
        var query = baseQuery(account, group: group)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func baseQuery(_ account: String, group: String?) -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        if let group { q[kSecAttrAccessGroup as String] = group }
        return q
    }
}
