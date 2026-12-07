import Foundation

/// 卡世界 API 错误。
enum APIError: LocalizedError {
    case network(Error)
    case httpStatus(Int)
    case httpStatusMessage(Int, String)
    case serverError(String)
    /// 带业务码的服务端错误（登录页用 code==2 判断验证码错误刷新图形验证码）。
    case serverErrorCode(Int, String)
    case invalidResponse
    /// 登录失效：接口返回登录失效码 10 或 12 时抛出。
    /// 调用方不要自己处理跳登录，KsAPI 会同时发 .ksSessionExpired
    /// 通知，AppState 统一清登录态。
    case sessionExpired
    /// 签名失败：RSA 加密失败（参数超长或公钥异常）。
    case signFailed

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
        case .serverErrorCode(_, let message):
            return message.isEmpty ? "服务器返回错误" : message
        case .invalidResponse:
            return "服务器返回的数据格式不对"
        case .sessionExpired:
            return "登录失效，请重新登录"
        case .signFailed:
            return "请求签名失败，请重试"
        }
    }
}

extension Notification.Name {
    /// 登录失效：KsAPI 在接口返回登录失效码时发出，AppState 订阅后
    /// 清登录态并跳登录页（趣好推 v1.0.9 的教训：失效码由网络层统一处理，
    /// 各页面不写自己的退出逻辑）。
    static let ksSessionExpired = Notification.Name("ksSessionExpired")
}

/// 卡世界接口客户端（v1.0.1，接通真实接口）。
///
/// 机制全部照抄站方 H5（`site/probe/index.07914ae8.js`，2026-12-07 静态分析
/// + 隧道实测，见 `site/API_HUNT_2026-12-07.md`）：
/// - Base `https://am.ksjhaoka.com`（API_URL = BASE_URL + "/"），路径 `api/...`；
/// - HTTPS + `Content-Type: application/json` + `platform: H5`，超时 60s；
/// - 每次请求加 `timestamp`（Unix 秒）；除 `api/admin/bank/check` 外，
///   参数（含 timestamp）JSON 后 RSA 公钥加密（PKCS#1 v1.5，见 KsCrypto）
///   得 `sign`：POST 的 JSON body 只有 `{sign}`（`put/goods/sort` 的
///   `goods` 字段明文随 sign 一起发），GET 的 query 只有 `sign=...`；
/// - 请求头 `Authorization: Bearer <token>`（有 token 时）；
/// - 包络 `{"code":0,"message":"...","data":{...}}`，HTTP 始终 200；
///   code==0 成功；code==10 或 12 登录失效；出错提示取 message，
///   无则取 data.msg，再无则「请求出错,稍后重试」。
/// - 响应目前是明文 JSON，不用解密（bundle 里的 responseDecode 零调用）。
enum KsAPI {
    /// 登录页所在源；am 与 amm / ksjhk / mm 是同一套系统，
    /// 选 am 是因为用户保存的登录信息与登录成功都在这个源上。
    static let siteBase = "https://am.ksjhaoka.com"
    /// API_URL = BASE_URL + "/"（bundle 模块 1568）。
    static let apiBase = siteBase + "/"
    static let loginPageURL = URL(string: siteBase + "/pages/agent_login")!
    /// 店铺前台（进入商城）：xm.ksjhaoka.com（号卡）；
    /// 卡券店铺 vip.ksjhaoka.com；AI 助理外链 ym2.ksjhaoka.com/kf7x2q.html。
    static let storeFrontURL = URL(string: "https://xm.ksjhaoka.com")!
    static let aiAssistantURL = URL(string: "https://ym2.ksjhaoka.com/kf7x2q.html")!
    /// 图片 CDN（bundle 模块 1568：IMG_URL）。
    static let imageBase = "https://cdn.ksjhaoka.com/"

    /// 登录后的 token：由 AuthStore 在登录/退出/启动时同步。
    static var token: String?

    /// URL query / 表单编码用的严格字符集：urlQueryAllowed 会放过 `+`/`&`/`=`，
    /// 站方按 form 语义会把 `+` 当空格、把 `&`/`=` 当分隔符，
    /// 所以这里只放过字母数字和 -._~，其余全部 percent 编码
    /// （哲风壁纸 v2.1.0 的教训：Base64 里的 `+` 必须编成 %2B）。
    static let strictFormAllowed: CharacterSet = {
        var set = CharacterSet.alphanumerics
        set.insert(charactersIn: "-._~")
        return set
    }()

    /// 明文随 sign 一起发的字段（bundle 模块 89aa `analysisParameter`）：
    /// 只有这两个接口有明文字段，其余接口的 payload 只有 sign。
    /// `bank/check` 全程不签名：只发除 capital 外的参数。
    private static let clearKeys: [String: [String]] = [
        "api/admin/put/goods/sort": ["goods"],
        "api/admin/bank/check": ["capital"],
    ]

    // MARK: - 签名与请求

    /// 照抄 bundle 模块 89aa 的 analysisParameter：
    /// 参数加 timestamp 后，明文字段留下，其余 JSON 加密成 sign。
    private static func signedPayload(path: String, params: [String: Any]) throws -> [String: Any] {
        var signParams = params
        signParams["timestamp"] = Int(Date().timeIntervalSince1970)
        if path == "api/admin/bank/check" {
            var out = signParams
            out.removeValue(forKey: "capital")
            return out
        }
        var clear: [String: Any] = [:]
        var toSign = signParams
        for key in clearKeys[path] ?? [] {
            if let value = toSign.removeValue(forKey: key) { clear[key] = value }
        }
        guard let jsonData = try? JSONSerialization.data(withJSONObject: toSign, options: []),
              let json = String(data: jsonData, encoding: .utf8),
              let sign = KsCrypto.encryptSign(plaintext: json) else {
            throw APIError.signFailed
        }
        clear["sign"] = sign
        return clear
    }

    private static func queryString(_ payload: [String: Any]) -> String {
        payload
            .sorted { $0.key < $1.key }
            .map { key, value in
                let k = key.addingPercentEncoding(withAllowedCharacters: strictFormAllowed) ?? key
                let v = (anyString(value) ?? "").addingPercentEncoding(withAllowedCharacters: strictFormAllowed) ?? ""
                return "\(k)=\(v)"
            }
            .joined(separator: "&")
    }

    /// 通用请求：返回包络里的 `data`（dict / array / 标量 / 空）。
    /// - GET：payload（只有 sign）放 query；
    /// - POST：payload（只有 sign）放 JSON body。
    static func request(path: String, method: String, params: [String: Any] = [:]) async throws -> Any {
        let payload = try signedPayload(path: path, params: params)
        var urlString = apiBase + path
        var body: Data?
        if method == "GET" {
            let qs = queryString(payload)
            if !qs.isEmpty { urlString += "?" + qs }
        } else {
            body = try? JSONSerialization.data(withJSONObject: payload, options: [])
        }
        guard let url = URL(string: urlString) else { throw APIError.invalidResponse }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = method
        urlRequest.timeoutInterval = 60
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("H5", forHTTPHeaderField: "platform")
        if let token, !token.isEmpty {
            urlRequest.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        }
        urlRequest.httpBody = body

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: urlRequest)
        } catch {
            throw APIError.network(error)
        }
        guard let httpResponse = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard httpResponse.statusCode == 200 else {
            let msg = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])
                .flatMap { anyString($0["msg"]) } ?? ""
            throw APIError.httpStatusMessage(httpResponse.statusCode, msg)
        }
        guard let json = try? JSONSerialization.jsonObject(with: data, options: [.allowFragments]) as? [String: Any] else {
            throw APIError.invalidResponse
        }
        let code = anyInt(json["code"]) ?? -1
        if code == 10 || code == 12 {
            NotificationCenter.default.post(name: .ksSessionExpired, object: nil)
            throw APIError.sessionExpired
        }
        guard code == 0 else {
            let message = anyString(json["message"])
                ?? (json["data"] as? [String: Any]).flatMap { anyString($0["msg"]) }
                ?? "请求出错,稍后重试"
            throw APIError.serverErrorCode(code, message)
        }
        return json["data"] ?? NSNull()
    }

    /// data 是 dict 时的快捷取法；不是 dict 返回空 dict（不抛错，
    /// 调用方按空数据渲染，字段缺失是常态）。
    static func requestDict(path: String, method: String, params: [String: Any] = [:]) async throws -> [String: Any] {
        anyDict(try await request(path: path, method: method, params: params)) ?? [:]
    }

    /// data 是 array 时的快捷取法；不是 array 返回空数组。
    static func requestArray(path: String, method: String, params: [String: Any] = [:]) async throws -> [Any] {
        anyArray(try await request(path: path, method: method, params: params)) ?? []
    }

    // MARK: - 登录会话校验

    /// 会话校验结果：valid 通过；expired 登录失效（token 已清）；
    /// networkError 网络错误（token 保留，等下一轮）。
    enum SessionCheck {
        case valid
        case expired
        case networkError
    }

    /// 进首页前调 `POST api/admin/info` 校验已存 token
    /// （趣好推 v1.0.9 的教训：先校验再进首页；失效码才清 token；
    /// 网络错误不清除、等下一轮）。
    static func validateSession() async -> SessionCheck {
        do {
            _ = try await request(path: "api/admin/info", method: "POST")
            return .valid
        } catch APIError.sessionExpired {
            return .expired
        } catch APIError.network {
            return .networkError
        } catch {
            // info 返回其他业务错：会话不可用，按失效处理。
            return .expired
        }
    }

    /// 退出登录：站方 H5 的 logout action 不调任何接口，
    /// 只清本地 token/isLogin/userInfo 并回登录页
    /// （主 bundle Vuex logout 动作原文）。
    /// 注意：`api/admin/user/logoff` 是注销账号（Userlogoff），
    /// 不是退出登录，退出时绝不能调它。
    static func logout() async {
        // 本地清登录态由 AuthStore.logout() 做；这里不调接口。
    }

    // MARK: - 登录

    /// 图形验证码：`POST api/admin/captcha`（无参）→ data:{key, img, sensitive}。
    static func captcha() async throws -> [String: Any] {
        try await requestDict(path: "api/admin/captcha", method: "POST")
    }

    /// 短信验证码：`POST api/admin/mobile/captcha` {mobile}。
    static func mobileCaptcha(mobile: String) async throws {
        _ = try await request(path: "api/admin/mobile/captcha", method: "POST", params: ["mobile": mobile])
    }

    /// 账号登录：{captcha, key, login_type:"account", name, password}
    /// → data:{token, is_tips, is_newtong, ...}。
    static func loginAccount(name: String, password: String, captcha: String, key: String) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/login", method: "POST", params: [
            "captcha": captcha, "key": key, "login_type": "account", "name": name, "password": password,
        ])
    }

    /// 短信登录：{captcha, key, login_type:"mobile", mobile}。
    static func loginMobile(mobile: String, captcha: String, key: String) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/login", method: "POST", params: [
            "captcha": captcha, "key": key, "login_type": "mobile", "mobile": mobile,
        ])
    }

    /// 用户信息：`POST api/admin/info`（无参）→ data 为用户对象。
    static func userInfo() async throws -> [String: Any] {
        try await requestDict(path: "api/admin/info", method: "POST")
    }

    // MARK: - 首页

    /// 首页三数：`POST api/admin/index/app` → data:{year_balance,
    /// month_freeze_balance, month_balance, ...}。
    static func indexApp() async throws -> [String: Any] {
        try await requestDict(path: "api/admin/index/app", method: "POST")
    }

    /// 产品列表：`POST api/admin/index/goods`。
    /// 首页默认 {current:1, size:6, status:1}；推广页用大参数。
    static func goodsSale(params: [String: Any]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/index/goods", method: "POST", params: params)
    }

    /// 通知：`POST api/admin/notice/new/list`（无参）→ data 为通知数组。
    static func noticeNewList() async throws -> [Any] {
        try await requestArray(path: "api/admin/notice/new/list", method: "POST")
    }

    /// 通知已读：`POST api/admin/notice/look` {id}。
    static func noticeLook(id: Any) async throws {
        _ = try await request(path: "api/admin/notice/look", method: "POST", params: ["id": id])
    }

    /// 全部通知：`POST api/admin/notice/all/list`（无参）。
    static func noticeAllList() async throws -> [String: Any] {
        try await requestDict(path: "api/admin/notice/all/list", method: "POST")
    }

    /// 红包/奖励：`POST api/admin/get/bonus/total` {current, size}。
    static func bonusTotal(params: [String: Any] = ["current": 1, "size": 20]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/get/bonus/total", method: "POST", params: params)
    }

    // MARK: - 佣金明细

    /// 佣金三数：`POST api/admin/app/data` → data:{add_up_balance,
    /// freeze_balance, agent_freeze_balance, account}。
    static func brokerageData() async throws -> [String: Any] {
        try await requestDict(path: "api/admin/app/data", method: "POST")
    }

    /// 佣金明细列表：`GET api/admin/brokerage/index`
    /// {size:20, current:1, type, status, period, keyword}。
    static func brokerageList(params: [String: Any]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/brokerage/index", method: "GET", params: params)
    }

    /// 卡券佣金：`GET api/admin/brokerage/kss` {status, period, kw} → data 为数组。
    static func kssBrokerage(params: [String: Any] = [:]) async throws -> [Any] {
        try await requestArray(path: "api/admin/brokerage/kss", method: "GET", params: params)
    }

    // MARK: - 近期收入

    /// 近期收入总览：`POST api/admin/index` {kind}，默认 kind:"haoka"。
    static func indexDashboard(kind: String = "haoka") async throws -> [String: Any] {
        try await requestDict(path: "api/admin/index", method: "POST", params: ["kind": kind])
    }

    /// 收入图表/订单统计：`POST api/admin/index/dashboard` {kind} 或 {select_time, kind}。
    static func dashboardOrder(params: [String: Any]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/index/dashboard", method: "POST", params: params)
    }

    /// 30 天数据：`POST api/admin/my/dashboard30`（无参）。
    static func dashboard30() async throws -> [String: Any] {
        try await requestDict(path: "api/admin/my/dashboard30", method: "POST")
    }

    // MARK: - 订单

    /// 订单列表：`GET api/admin/order`
    /// {current:1, size:10, keyword:"", status:"", source:"",
    ///  is_activate:"", goods_id:"", is_mobile:true}。
    static func orderList(params: [String: Any]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/order", method: "GET", params: params)
    }

    /// 订单统计：`GET api/admin/order/total`（与列表共用同一 param）。
    static func orderTotal(params: [String: Any]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/order/total", method: "GET", params: params)
    }

    /// 订单详情：`POST api/admin/show/order` {id}。
    static func orderShow(id: Any) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/show/order", method: "POST", params: ["id": id])
    }

    /// 订单备注：`POST api/admin/orders/label` {id, label}。
    static func orderLabel(id: Any, label: String) async throws {
        _ = try await request(path: "api/admin/orders/label", method: "POST", params: ["id": id, "label": label])
    }

    /// 查物流：`POST api/index/order/express` {order_no} → data 为数组。
    static func orderExpress(orderNo: String) async throws -> [Any] {
        try await requestArray(path: "api/index/order/express", method: "POST", params: ["order_no": orderNo])
    }

    /// 商品筛选（运营商分类）：`POST api/admin/getAllGoods` {category_id} → data 为数组。
    static func allGoods(categoryId: Int) async throws -> [Any] {
        try await requestArray(path: "api/admin/getAllGoods", method: "POST", params: ["category_id": categoryId])
    }

    /// 卡券订单列表：`GET api/admin/store_kss_mobile/order/list`。
    static func kssOrderList(params: [String: Any]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/store_kss_mobile/order/list", method: "GET", params: params)
    }

    /// 卡券订单详情：`POST api/admin/store_kss_mobile/order/show` {id}。
    static func kssOrderShow(id: Any) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/store_kss_mobile/order/show", method: "POST", params: ["id": id])
    }

    // MARK: - 商品

    /// 商品详情：`POST api/admin/getGoods/details` {id}。
    static func goodsDetails(id: Any) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/getGoods/details", method: "POST", params: ["id": id])
    }

    /// 生成海报：`POST api/admin/poster/goods` {id} → data 含 poster。
    static func goodsPoster(id: Any) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/poster/goods", method: "POST", params: ["id": id])
    }

    /// AI 推广文案：`POST api/admin/random/library` {type:3} → data 为文案字符串。
    static func goodsLibrary() async throws -> Any {
        try await request(path: "api/admin/random/library", method: "POST", params: ["type": 3])
    }

    /// 卡券在售列表：`GET api/admin/store_kss_mobile/sale`（分页 param）。
    static func kssSale(params: [String: Any]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/store_kss_mobile/sale", method: "GET", params: params)
    }

    // MARK: - 提现

    /// 提现账户与余额：`POST api/admin/bank/user`（空数组参数）
    /// → data:{balance, freeze_balance, ...}。
    static func bankUser() async throws -> [String: Any] {
        try await requestDict(path: "api/admin/bank/user", method: "POST", params: [:])
    }

    /// 提交提现：`POST api/admin/withdraw/add` {amount, bank_id}。
    static func withdrawAdd(amount: String, bankId: Any) async throws {
        _ = try await request(path: "api/admin/withdraw/add", method: "POST", params: ["amount": amount, "bank_id": bankId])
    }

    /// 我的提现记录：`GET api/admin/withdraw/user` {size, current, status}。
    static func withdrawLog(params: [String: Any]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/withdraw/user", method: "GET", params: params)
    }

    /// 资金变动记录：`GET api/admin/wallet/log` {size, current} → data:{list, pagination}。
    static func walletLog(params: [String: Any]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/wallet/log", method: "GET", params: params)
    }

    /// 代理提现审核列表：`GET api/admin/withdraw/index` {size, current, status}。
    static func withdrawAgent(params: [String: Any]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/withdraw/index", method: "GET", params: params)
    }

    // MARK: - 我的 / 店铺 / 代理

    /// 我的店铺：`POST api/admin/store/show`（无参）。
    static func myStore() async throws -> [String: Any] {
        try await requestDict(path: "api/admin/store/show", method: "POST")
    }

    /// 店铺海报：`POST api/admin/store/poster` {type}，
    /// type:1 招募代理海报 / type:2 店铺分享海报；生成后重拉 userInfo 取新海报。
    static func storePoster(params: [String: Any] = [:]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/store/poster", method: "POST", params: params)
    }

    /// 代理列表：`GET api/admin/adminUser` {current, size, keyword}。
    static func agentList(params: [String: Any]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/adminUser", method: "GET", params: params)
    }

    /// 代理数据：`POST api/admin/index/agent/data`（空数组参数）。
    static func agentData() async throws -> [String: Any] {
        try await requestDict(path: "api/admin/index/agent/data", method: "POST", params: [:])
    }

    /// 新增代理：`POST api/admin/adminUser`，表单
    /// {name, nick_name, mobile, password, brokerage:10, status:1}。
    static func addAgent(params: [String: Any]) async throws {
        _ = try await request(path: "api/admin/adminUser", method: "POST", params: params)
    }

    /// 店铺字段：`POST api/admin/store/field` {field, value}
    ///（field="brokerage" 时改佣金差，0–40 整数）。
    static func storeField(field: String, value: Any) async throws {
        _ = try await request(path: "api/admin/store/field", method: "POST", params: ["field": field, "value": value])
    }

    /// 历史通知：`GET api/admin/notice/list`（分页 param）。
    static func noticeList(params: [String: Any]) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/notice/list", method: "GET", params: params)
    }

    // MARK: - 卡券日历

    /// 卡券收益日历：`GET api/admin/store_kss_mobile/income_calendar`
    /// {mode:"day"|"month"} → data:{days|months, total}。
    static func incomeCalendar(mode: String) async throws -> [String: Any] {
        try await requestDict(path: "api/admin/store_kss_mobile/income_calendar", method: "GET", params: ["mode": mode])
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
