import Foundation
import Security

/// Keychain 最小封装：只存 token 与用户信息 JSON，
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

/// 登录状态（v1.0.1：原生登录 + 真实接口）。
///
/// 键名照抄站方 H5（`site/API_HUNT_2026-12-07.md` §4）：
/// - `token`：登录成功后写入，请求头 `Authorization: Bearer <token>`；
/// - `userInfo`：用户信息对象（`POST api/admin/info` 的 data）；
/// - `isLogin`：布尔登录态；
/// - `is_tips` / `is_newtong`：登录返回 data 里带的两个标志位。
/// 退出登录时清 `token`、`isLogin`、`userInfo`。
@MainActor
final class AuthStore: ObservableObject {
    @Published private(set) var token: String?
    /// 用户信息对象（`api/admin/info` 的 data 原样保存的 JSON，
    /// 各页按 `site/FIELDS_MINED_2026-12-07.md` 里的字段名读取）。
    @Published private(set) var userInfo: [String: Any]?
    /// 登录返回的两个标志位（原样保存，不解释含义）。
    @Published private(set) var isTips: String?
    @Published private(set) var isNewtong: String?

    private enum Keys {
        static let token = "ks.token"
        static let userInfo = "ks.userInfo"
        static let isLogin = "ks.isLogin"
        static let isTips = "ks.is_tips"
        static let isNewtong = "ks.is_newtong"
    }

    var isLoggedIn: Bool { token != nil && !(token?.isEmpty ?? true) }

    init() {
        token = KeychainStore.load(account: Keys.token)
        KsAPI.token = token
        if let json = KeychainStore.load(account: Keys.userInfo),
           let data = json.data(using: .utf8),
           let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            userInfo = dict
        }
        isTips = UserDefaults.standard.string(forKey: Keys.isTips)
        isNewtong = UserDefaults.standard.string(forKey: Keys.isNewtong)
    }

    /// 登录成功后保存：token + 用户信息 + 两个标志位。
    /// isLogin 标记为真。
    func applyLogin(token: String, userInfo: [String: Any], isTips: String?, isNewtong: String?) {
        self.token = token
        KsAPI.token = token
        KeychainStore.save(token, account: Keys.token)
        self.userInfo = userInfo
        if let jsonData = try? JSONSerialization.data(withJSONObject: userInfo, options: []),
           let json = String(data: jsonData, encoding: .utf8) {
            KeychainStore.save(json, account: Keys.userInfo)
        }
        self.isTips = isTips
        self.isNewtong = isNewtong
        if let isTips { UserDefaults.standard.set(isTips, forKey: Keys.isTips) }
        if let isNewtong { UserDefaults.standard.set(isNewtong, forKey: Keys.isNewtong) }
        UserDefaults.standard.set(true, forKey: Keys.isLogin)
    }

    /// 只更新用户信息（登录后调 info、或进首页前校验时）。
    func updateUserInfo(_ info: [String: Any]) {
        userInfo = info
        if let jsonData = try? JSONSerialization.data(withJSONObject: info, options: []),
           let json = String(data: jsonData, encoding: .utf8) {
            KeychainStore.save(json, account: Keys.userInfo)
        }
    }

    /// 登录失效时调用：清掉旧 token 与登录态，留在登录页让用户重登
    /// （趣好推 v1.0.9 闪屏的教训：失效的旧 token 必须清掉，
    /// 否则下一轮又读到它、又进首页、又被踢出来回切）。
    func clearStaleSession() {
        token = nil
        userInfo = nil
        isTips = nil
        isNewtong = nil
        KsAPI.token = nil
        KeychainStore.delete(account: Keys.token)
        KeychainStore.delete(account: Keys.userInfo)
        UserDefaults.standard.removeObject(forKey: Keys.isLogin)
        UserDefaults.standard.removeObject(forKey: Keys.isTips)
        UserDefaults.standard.removeObject(forKey: Keys.isNewtong)
    }

    func logout() {
        clearStaleSession()
    }
}
