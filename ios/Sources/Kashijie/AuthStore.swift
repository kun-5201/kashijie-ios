import Foundation
import Security

/// Keychain 最小封装：只存 token 与登录态快照，
/// 不用 UserDefaults 明文存任何密码类东西。
enum KeychainStore {
    private static let service = "com.kun5201.kashijie"

    @discardableResult
    static func save(_ value: String, account: String) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }
        delete(account: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    static func load(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8), !value.isEmpty
        else { return nil }
        return value
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

/// 登录后站内 WebView 的 localStorage 快照（键名 → 值）。
///
/// 卡世界是 uni-app H5，登录态存在 localStorage 里，但键名至今未知
/// （接口与 JS 未看到，GAP_AUDIT.md §5 第 2 条）。LoginView 登录成功后
/// 用 JS 枚举全部键，一字不改地存进 Keychain（键名列表另存一份进
/// UserDefaults，供审计对照）；token 取键名恰好为 "token" 的值，
/// 没有这个键时 token 为空、登录态走 cookieAuth。
/// 键名一经手机浏览器探查确认，就在这里把取值改成定值，并更新
/// GAP_AUDIT.md §5 第 2 条。
struct LocalStorageSnapshot {
    /// 键名 → 值（全部来自站内页实测枚举，不编造）。
    let values: [String: String]

    var keys: [String] { values.keys.sorted() }

    /// 优先取 "token" 键；没有时不猜，返回 nil。
    var tokenValue: String? {
        guard let v = values["token"], !v.isEmpty else { return nil }
        return v
    }

    /// 任一非空值（用于 validateSession 的“站内有登录态”信号）。
    var anyNonEmptyValue: String? {
        values.values.first { !$0.isEmpty }
    }
}

/// 登录状态。
@MainActor
final class AuthStore: ObservableObject {
    @Published private(set) var token: String?
    /// token 键名未确认、但站内页已登录时为真：登录态靠 WebView 的
    /// Cookie，原生接口调用等 token 键确认后再接。
    @Published private(set) var cookieAuth = false
    /// 登录成功时枚举到的 localStorage 键名（审计对照用，不含值）。
    @Published private(set) var storageKeys: [String] = []

    private enum Keys {
        static let token = "ks.token"
        static let storageKeys = "ks.storageKeys"
        static let snapshotPrefix = "ks.ls."
    }

    var isLoggedIn: Bool { (token != nil && !(token?.isEmpty ?? true)) || cookieAuth }

    init() {
        token = KeychainStore.load(account: Keys.token)
        KsAPI.token = token
        storageKeys = UserDefaults.standard.stringArray(forKey: Keys.storageKeys) ?? []
        if token == nil, !storageKeys.isEmpty {
            // 上次登录没拿到 "token" 键：恢复 cookieAuth，让用户直接进首页，
            // 接口接通前不因“没 token”反复踢回登录页（见 APIClient 的说明）。
            cookieAuth = true
        }
    }

    /// 登录成功后保存 localStorage 快照。
    /// 返回 token（键名 "token" 的值，没有则为 nil）。
    @discardableResult
    func applyLoginSnapshot(_ snapshot: LocalStorageSnapshot) -> String? {
        storageKeys = snapshot.keys
        UserDefaults.standard.set(storageKeys, forKey: Keys.storageKeys)
        for (key, value) in snapshot.values where !value.isEmpty {
            KeychainStore.save(value, account: Keys.snapshotPrefix + key)
        }
        if let t = snapshot.tokenValue {
            token = t
            KsAPI.token = t
            KeychainStore.save(t, account: Keys.token)
            cookieAuth = false
        } else {
            token = nil
            KsAPI.token = nil
            cookieAuth = true
        }
        return token
    }

    /// 登录失效时调用：清掉旧 token 与快照，留在登录页让用户重登
    /// （趣好推 v1.0.9 闪屏的教训：失效的旧 token 必须清掉，
    /// 否则下一轮又读到它、又进首页、又被踢出来回切）。
    func clearStaleSession() {
        token = nil
        cookieAuth = false
        KsAPI.token = nil
        KeychainStore.delete(account: Keys.token)
        for key in storageKeys {
            KeychainStore.delete(account: Keys.snapshotPrefix + key)
        }
        storageKeys = []
        UserDefaults.standard.removeObject(forKey: Keys.storageKeys)
    }

    func logout() {
        clearStaleSession()
    }
}
