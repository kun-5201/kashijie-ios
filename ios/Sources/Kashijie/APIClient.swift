import Foundation

/// 卡世界 API 错误。
enum APIError: LocalizedError {
    case network(Error)
    case httpStatus(Int)
    case httpStatusMessage(Int, String)
    case serverError(String)
    case invalidResponse
    /// 登录失效：由未来接通的接口在返回登录失效码时抛出。
    /// 调用方不要自己处理跳登录，KsAPI 会同时发 .ksSessionExpired
    /// 通知，AppState 统一清登录态。
    /// 注意：登录失效码的具体数值至今未知（接口与 JS 未看到），
    /// 见 GAP_AUDIT.md §5；数值确认前本分支不会被触发。
    case sessionExpired
    /// 接口尚未接通：调用了还没发现地址的接口。
    case endpointUnknown(String)

    var errorDescription: String? {
        switch self {
        case .network(let error):
            return "网络请求失败：\(error.localizedDescription)"
        case .httpStatus(let code):
            return "服务器返回异常状态码 \(code)"
        case .httpStatusMessage(let code, let message):
            return message.isEmpty ? "服务器返回异常状态码 \(code)" : message
        case .serverError(let message):
            return message.isEmpty ? "服务器返回错误" : message
        case .invalidResponse:
            return "服务器返回的数据格式不对"
        case .sessionExpired:
            return "登录失效，请重新登录"
        case .endpointUnknown(let what):
            return "\(what)接口待接入"
        }
    }
}

extension Notification.Name {
    /// 登录失效：KsAPI 在接口返回登录失效码时发出，AppState 订阅后
    /// 清登录态并跳登录页（趣好推 v1.0.9 的教训：失效码由网络层统一处理，
    /// 各页面不写自己的退出逻辑）。
    static let ksSessionExpired = Notification.Name("ksSessionExpired")
}

/// 卡世界接口客户端（v1.0.0 脚手架）。
///
/// 已知事实（GAP_AUDIT.md §1，2026-12-06 用户手机浏览器实测）：
/// - 代理系统同源：am.ksjhaoka.com / amm.ksjhaoka.com / ksjhk.com /
///   mm.ksjhaoka.com 是同一套「卡世界系统」（登录页标题「卡世界系统」），
///   ksjhk.com/pages/agent_login 打开后跳到 mm.ksjhaoka.com。
/// - 登录页：https://am.ksjhaoka.com/pages/agent_login，uni-app 风格路由
///   /pages/...，初次加载约 15–20 秒空白。
/// - 登录方式：账号登录（账号或手机号 + 密码 + 图形验证码）或短信登录。
///
/// 未知、因此本文件**不写**的事实（一律见 GAP_AUDIT.md §5，不许猜）：
/// - 任何接口的地址、方法、参数、响应信封格式、登录失效码数值；
/// - 登录后 token 的 localStorage 键名（登录时枚举实测，见 AuthStore）；
/// - 用户信息接口地址（LoginView 的校验因此暂用站内页信号，见下）。
///
/// 约定：接口地址一经手机浏览器探查确认，就按本文件的 get/postForm
/// 在下面加方法，并把 GAP_AUDIT.md §5 对应条目标成已确认。
enum KsAPI {
    /// 登录页所在源；am 与 amm / ksjhk / mm 是同一套系统，
    /// 选 am 是因为用户保存的登录信息与登录成功都在这个源上。
    static let siteBase = "https://am.ksjhaoka.com"
    static let loginPageURL = URL(string: siteBase + "/pages/agent_login")!
    /// 店铺前台（进入商城）：xm.ksjhaoka.com（号卡）；
    /// 卡券店铺 vip.ksjhaoka.com；AI 助理外链 ym2.ksjhaoka.com/kf7x2q.html。
    static let storeFrontURL = URL(string: "https://xm.ksjhaoka.com")!
    static let aiAssistantURL = URL(string: "https://ym2.ksjhaoka.com/kf7x2q.html")!

    /// 登录后的 token：由 AuthStore 在登录/退出/启动时同步。
    /// 键名未确认前，token 可能为空（见 AuthStore.localStorageSnapshot），
    /// 此时登录态靠站内 WebView 的 Cookie，见 cookieAuth。
    static var token: String?

    /// 表单编码用的严格字符集：urlQueryAllowed 会放过 `+`/`&`/`=`，
    /// 站方按 form 语义会把 `+` 当空格、把 `&`/`=` 当分隔符，
    /// 所以这里只放过字母数字和 -._~，其余全部 percent 编码
    /// （哲风壁纸 v2.1.0 的教训：Base64 里的 `+` 必须编成 %2B）。
    static let strictFormAllowed: CharacterSet = {
        var set = CharacterSet.alphanumerics
        set.insert(charactersIn: "-._~")
        return set
    }()

    static func formEncode(_ form: [String: String]) -> Data {
        let body = form
            .sorted { $0.key < $1.key }
            .map { key, value in
                let k = key.addingPercentEncoding(withAllowedCharacters: strictFormAllowed) ?? key
                let v = value.addingPercentEncoding(withAllowedCharacters: strictFormAllowed) ?? value
                return "\(k)=\(v)"
            }
            .joined(separator: "&")
        return Data(body.utf8)
    }

    private static func makeRequest(
        url: URL,
        method: String,
        form: [String: String]? = nil,
        timeout: TimeInterval = 15
    ) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token, !token.isEmpty {
            request.setValue(token, forHTTPHeaderField: "token")
        }
        if let form {
            request.setValue("application/x-www-form-urlencoded;charset=UTF-8", forHTTPHeaderField: "Content-Type")
            request.httpBody = formEncode(form)
        }
        return request
    }

    /// 通用 JSON 请求：返回解析后的 JSON（dict / array / 标量）。
    /// 信封格式未知，不在这里解信封；调用方拿到原始 JSON 后按
    /// GAP_AUDIT.md 里确认的格式解析。HTTP 非 200 时抛错。
    static func requestJSON(_ request: URLRequest) async throws -> Any {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError.network(error)
        }
        guard let httpResponse = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard httpResponse.statusCode == 200 else {
            let msg = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])
                .flatMap { anyString($0["msg"]) } ?? ""
            throw APIError.httpStatusMessage(httpResponse.statusCode, msg)
        }
        guard let json = try? JSONSerialization.jsonObject(with: data, options: [.allowFragments]) else {
            throw APIError.invalidResponse
        }
        return json
    }

    /// GET：query 拼在 URL 上（严格编码）。
    static func get(path: String, query: [String: String] = [:], timeout: TimeInterval = 15) async throws -> Any {
        var urlString = siteBase + path
        let items = query.filter { !$0.value.isEmpty }
        if !items.isEmpty {
            let qs = items.sorted { $0.key < $1.key }.map { key, value in
                let k = key.addingPercentEncoding(withAllowedCharacters: strictFormAllowed) ?? key
                let v = value.addingPercentEncoding(withAllowedCharacters: strictFormAllowed) ?? value
                return "\(k)=\(v)"
            }.joined(separator: "&")
            urlString += "?" + qs
        }
        guard let url = URL(string: urlString) else { throw APIError.invalidResponse }
        return try await requestJSON(makeRequest(url: url, method: "GET", timeout: timeout))
    }

    /// POST 表单。
    static func postForm(path: String, form: [String: String] = [:], timeout: TimeInterval = 15) async throws -> Any {
        guard let url = URL(string: siteBase + path) else { throw APIError.invalidResponse }
        return try await requestJSON(makeRequest(url: url, method: "POST", form: form, timeout: timeout))
    }

    // MARK: - 登录会话校验（v1.0.0：站内页信号，未接用户信息接口）

    /// 校验一次登录会话是否成立。
    ///
    /// 趣好推的教训（v1.0.9 修闪屏）：读到 token 先调一次用户信息接口
    /// 校验，通过才进首页；登录失效码就清掉旧 token 留在登录页；
    /// 网络错误不清除、等下一轮。
    ///
    /// 卡世界 v1.0.0 暂时做不到这一步——用户信息接口地址未知
    /// （GAP_AUDIT.md §5 第 1 条）。在接口确认前，校验用站内页自己的
    /// 信号（LoginView 传入）：
    /// - 站内页已离开 /pages/agent_login（登录成功后系统自己跳走）；
    /// - localStorage 里有非空的登录态值（枚举实测，见 AuthStore）。
    /// 两者都满足才算登录成功；只满足其一时继续轮询，不进首页。
    /// 用户信息接口一确认，立刻改成先调它校验（调用点就是这里，
    /// 不用改 LoginView），并把本注释与 GAP_AUDIT.md §5 第 1 条更新。
    static func validateSession(leftLoginPage: Bool, storedAuthValue: String?) async -> Bool {
        guard leftLoginPage else { return false }
        guard let storedAuthValue, !storedAuthValue.isEmpty else { return false }
        // TODO(接口待接入)：用户信息接口确认后，在这里先调它；
        // 返回登录失效码时清 token 并返回 false（留在登录页）；
        // 网络错误时返回 false 但不清除（等下一轮）。
        return true
    }

    /// 退出登录：接口地址未知，v1.0.0 只清本地登录态。
    /// TODO(接口待接入)：退出接口确认后在这里调一次。
    static func logout() async throws {
        // 本地清登录态由 AuthStore.logout() 做；这里不抛错。
    }
}

// MARK: - 宽松 JSON 取值（服务端数字常以字符串下发，字段缺失是常态）

/// 任意 JSON 值 → 字符串。
func anyString(_ value: Any?) -> String? {
    switch value {
    case let s as String:
        return s
    case let n as NSNumber:
        return n.stringValue
    case let i as Int:
        return String(i)
    case let d as Double:
        return String(d)
    default:
        return nil
    }
}

/// 任意 JSON 值 → Double。
func anyDouble(_ value: Any?) -> Double? {
    switch value {
    case let d as Double:
        return d
    case let n as NSNumber:
        return n.doubleValue
    case let s as String:
        return Double(s)
    case let i as Int:
        return Double(i)
    default:
        return nil
    }
}

/// 任意 JSON 值 → Int。
func anyInt(_ value: Any?) -> Int? {
    switch value {
    case let i as Int:
        return i
    case let n as NSNumber:
        return n.intValue
    case let d as Double:
        return Int(d)
    case let s as String:
        return Int(s)
    default:
        return nil
    }
}

/// 任意 JSON 值 → Bool。
func anyBool(_ value: Any?) -> Bool? {
    switch value {
    case let b as Bool:
        return b
    case let n as NSNumber:
        return n.boolValue
    case let s as String:
        return s == "1" || s.lowercased() == "true"
    case let i as Int:
        return i != 0
    default:
        return nil
    }
}

/// 任意 JSON 值 → 字典。
func anyDict(_ value: Any?) -> [String: Any]? {
    value as? [String: Any]
}

/// 任意 JSON 值 → 数组。
func anyArray(_ value: Any?) -> [Any]? {
    value as? [Any]
}
