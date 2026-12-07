import Foundation

// MARK: - 模型（v1.0.1：按真实接口响应字段）
//
// 字段来源：`site/FIELDS_MINED_2026-12-07.md`（JS 分块静态分析，
// 每个字段都有分块 render 代码为证）。字段缺失是常态，
// 全部用可选值 + 宽松取值（anyString/anyDouble/anyInt），
// 读不到就显示“—”或留空，不编数据。

/// 分页：站方只保证 `pages` 一定返回（翻页判断用它）；
/// total/current/size 是否返回未知，全部可选。
struct KsPagination {
    var total: Int?
    var current: Int?
    var size: Int?
    var pages: Int?

    init(dict: [String: Any]?) {
        total = anyInt(dict?["total"])
        current = anyInt(dict?["current"])
        size = anyInt(dict?["size"])
        pages = anyInt(dict?["pages"])
    }
}

/// 列表响应：`{list, pagination}`。
struct KsListPage<T> {
    var items: [T]
    var pagination: KsPagination
}

/// 登录账号信息：`POST api/admin/info` 的 data。
struct AccountInfo {
    var id: Any?
    var name: String?
    var displayName: String?
    var mobile: String?
    var avatar: String?
    var storeId: String?
    var storeName: String?
    var isPartner: Bool?
    var isAdministrators: Bool?

    init(dict: [String: Any]) {
        id = dict["id"]
        name = anyString(dict["name"])
        displayName = anyString(dict["display_name"])
        mobile = anyString(dict["mobile"])
        avatar = anyString(dict["avatar"])
        storeId = anyString(dict["store_id"])
        if let store = anyDict(dict["store"]) {
            if storeId == nil { storeId = anyString(store["store_id"]) }
            storeName = anyString(store["store_name"])
        }
        isPartner = anyBool(dict["is_partner"])
        isAdministrators = anyBool(dict["isAdministrators"])
    }
}

/// 首页 / 佣金三数共用的收益对象。
/// - indexApp：year_balance / month_freeze_balance / month_balance；
/// - app/data：add_up_balance / freeze_balance / agent_freeze_balance / account。
struct KsIncomeNumbers {
    var yearBalance: Double?
    var monthFreezeBalance: Double?
    var monthBalance: Double?
    var addUpBalance: Double?
    var freezeBalance: Double?
    var agentFreezeBalance: Double?
    var account: Double?

    init(dict: [String: Any]) {
        yearBalance = anyDouble(dict["year_balance"])
        monthFreezeBalance = anyDouble(dict["month_freeze_balance"])
        monthBalance = anyDouble(dict["month_balance"])
        addUpBalance = anyDouble(dict["add_up_balance"])
        freezeBalance = anyDouble(dict["freeze_balance"])
        agentFreezeBalance = anyDouble(dict["agent_freeze_balance"])
        account = anyDouble(dict["account"])
    }
}

/// 号卡商品（`api/admin/index/goods` list 项）。
struct KsProduct: Identifiable {
    var id: String { anyString(raw["goods_id"]) ?? anyString(raw["id"]) ?? UUID().uuidString }
    var raw: [String: Any]

    var shortName: String? { anyString(raw["short_name"]) }
    var name: String? { anyString(raw["name"]) }
    var goodsId: String? { anyString(raw["goods_id"]) ?? anyString(raw["id"]) }
    var mainImage: String? { anyString(raw["main_img"]) ?? anyString(raw["img"]) }
    var agentBrokerage: Double? { anyDouble(raw["agent_brokerage"]) }
    var brokerageType: Int? { anyInt(raw["brokerage_type"]) }
    /// 2/4/5 = 秒返佣金，其余 = 佣金。
    var isInstantBrokerage: Bool {
        guard let type = brokerageType else { return false }
        return type == 2 || type == 4 || type == 5
    }
    var otherBrokerage: Double? { anyDouble(raw["other_brokerage"]) }
    var hasBonus: Bool { anyInt(raw["p_status"]) == 1 }
    var packageAttribution: String? { anyString(raw["package_attribution"]) }
    var delivery: String? { anyString(raw["delivery"]) }
    var optionNumber: String? { anyString(raw["option_number"]) }
    var ageLimit: String? { anyString(raw["age_limit"]) }
    var activateType: String? { anyString(raw["activate_type"]) }
    var commission: String? { anyString(raw["commission"]) }
    var initialChargeChannel: String? { anyString(raw["initial_charge_channel"]) }
    var forbiddenArea: String? { anyString(raw["forbidden_area"]) }
    var detail: String? { anyString(raw["detail"]) }

    /// 详情页推广链接：HOME_URL + "/show/?s=" + store_id + "&id=" + goods.id。
    func seoURL(storeId: String?) -> URL? {
        guard let storeId, !storeId.isEmpty else { return nil }
        return URL(string: "https://ym1.ksjhaoka.com/show/?s=\(storeId)&id=\(anyString(raw["id"]) ?? anyString(raw["goods_id"]) ?? "")")
    }
}

/// 卡券在售商品（`kss.sale` list 项：按 brand 分组，组内 specs）。
struct KsKssCard: Identifiable {
    var id: String { brand }
    var raw: [String: Any]

    var brand: String { anyString(raw["brand"]) ?? "—" }
    var title: String? { anyString(raw["title"]) }
    var typeText: String? { anyString(raw["type_text"]) }
    var client: String? { anyString(raw["client"]) }
    var categoryName: String? { anyString(raw["category_name"]) }
    var goodsImage: String? { anyString(raw["goods_img"]) }
    var groups: [[String: Any]] { anyArray(raw["groups"])?.compactMap { anyDict($0) } ?? [] }
    /// 全部规格（goods_id / goods_img / period）。
    var specs: [[String: Any]] {
        groups.flatMap { group in
            anyArray(group["specs"])?.compactMap { anyDict($0) } ?? []
        }
    }
}

/// 订单（`api/admin/order` list 项 + 详情弹窗字段）。
struct KsOrder: Identifiable {
    var id: String { anyString(raw["id"]) ?? UUID().uuidString }
    var raw: [String: Any]

    var goodsText: String? { anyString(raw["goods_text"]) }
    var goodsIds: String? { anyString(raw["goods_ids"]) }
    var orderNo: String? { anyString(raw["order_no"]) }
    var consignee: String? { anyString(raw["consignee"]) }
    var status: Int? { anyInt(raw["status"]) }
    var statusText: String? { anyString(raw["statuss"]) }
    var isActivate: Int? { anyInt(raw["is_activate"]) }
    var activateText: String? { anyString(raw["is_activates"]) }
    var reason: String? { anyString(raw["reason"]) }
    var shippingTime: Int? { anyInt(raw["shipping_time"]) }
    var createdTime: String? { anyString(raw["created_time"]) }
    var updateTime: String? { anyString(raw["update_time"]) }
    var phone: String? { anyString(raw["phone"]) }
    var optionPhone: String? { anyString(raw["option_phone"]) }
    var waybillNo: String? { anyString(raw["waybill_no"]) }
    var waybillFirm: String? { anyString(raw["waybill_firm"]) }
    var idCardNo: String? { anyString(raw["id_card_no"]) }
    var image: String? { anyString(raw["img"]) }
    var detail: String? { anyString(raw["detail"]) }
    var address: String {
        [anyString(raw["provinces"]), anyString(raw["citys"]), anyString(raw["districts"]), anyString(raw["address"])]
            .compactMap { $0 }.joined()
    }
    /// 订单来源是前端算的：userInfo.store.id == store_id → 我的订单，否则代理订单。
    func sourceText(myStoreId: String?) -> String {
        guard let myStoreId, !myStoreId.isEmpty else { return "—" }
        return anyString(raw["store_id"]) == myStoreId ? "我的订单" : "代理订单"
    }
}

/// 订单统计（`api/admin/order/total`）。
struct KsOrderTotal {
    var orderTotal: Int?
    var activateTotal: Int?
    var myOrderTotal: Int?
    var otherOrderTotal: Int?
    var noActivateTotal: Int?
    var loseOrderTotal: Int?
    var waitOrderTotal: Int?
    var shipmentOrderTotal: Int?
    var shippedOrderTotal: Int?

    init(dict: [String: Any]) {
        orderTotal = anyInt(dict["order_total"])
        activateTotal = anyInt(dict["activate_total"])
        myOrderTotal = anyInt(dict["my_order_total"])
        // 注意：服务端字段名拼写就是 other_order_tatal，不是 total。
        otherOrderTotal = anyInt(dict["other_order_tatal"])
        noActivateTotal = anyInt(dict["no_activate_total"])
        loseOrderTotal = anyInt(dict["lose_order_total"])
        waitOrderTotal = anyInt(dict["wait_order_total"])
        shipmentOrderTotal = anyInt(dict["shipment_order_total"])
        shippedOrderTotal = anyInt(dict["shipped_order_total"])
    }
}

/// 订单详情（`api/admin/show/order`）。
struct KsOrderDetail {
    var raw: [String: Any]

    var goodsImage: String? { anyString(raw["goods_img"]) }
    var goodsIds: String? { anyString(raw["goods_ids"]) }
    var label: String? { anyString(raw["label"]) }
    var statusText: String? { anyString(raw["statuss"]) }
    var activateText: String? { anyString(raw["is_activates"]) }
    var adminName: String? { anyString(raw["admin_name"]) }
    var consignee: String? { anyString(raw["consignee"]) }
    var phone: String? { anyString(raw["phone"]) }
    var idCardNo: String? { anyString(raw["id_card_no"]) }
    var orderNo: String? { anyString(raw["order_no"]) }
    var waybillFirm: String? { anyString(raw["waybill_firm"]) }
    var waybillNo: String? { anyString(raw["waybill_no"]) }
    var optionPhone: String? { anyString(raw["option_phone"]) }
    var failReason: String? { anyString(raw["fail_reason"]) }
    var updateTime: String? { anyString(raw["update_time"]) }
    var address: String {
        [anyString(raw["provinces"]), anyString(raw["citys"]), anyString(raw["districts"]), anyString(raw["address"])]
            .compactMap { $0 }.joined()
    }
    /// 最新动态：fail_reason 里最后一个 […] 的内容（去 URL、去提示语）。
    var latestDynamic: String? {
        guard let text = failReason else { return nil }
        let matches = text.matches(of: /\[([^\]]+)\]/).map { String($0.1) }
        guard let last = matches.last else { return text }
        return last
            .replacingOccurrences(of: "请尽快使用激活链接", with: "")
            .replacingOccurrences(of: "补全审核通过后发货", with: "")
            .trimmingCharacters(in: .whitespaces)
    }
    /// 最新动态里的第一个 http(s) 链接。
    var dynamicLink: String? {
        guard let text = failReason else { return nil }
        return text.matches(of: /https?:\/\/[^\s\]\)]+/).first.map { String($0.0) }
    }
}

/// 佣金明细条目（`api/admin/brokerage/index` list 项）。
struct KsCommissionItem: Identifiable {
    var id: String { anyString(raw["id"]) ?? UUID().uuidString }
    var raw: [String: Any]

    var storeAdminName: String? { anyString(raw["store_admin_name"]) }
    var adminName: String? { anyString(raw["admin_name"]) }
    var isKss: Bool { anyBool(raw["is_kss"]) ?? false }
    var type: Int? { anyInt(raw["type"]) }
    /// 卡券时 type==3 是活动奖励，否则卡券订单；号卡是号卡订单。
    var orderKindText: String {
        if isKss { return type == 3 ? "活动奖励：" : "卡券订单：" }
        return "号卡订单："
    }
    var orderNo: String? { anyString(raw["order_no"]) }
    var statusText: String? { anyString(raw["status_text"]) }
    var remark: String? { anyString(raw["remark"]) }
    var brokerageText: String? { anyString(raw["brokerage_text"]) }
    var brokerageValue: Double? { anyDouble(raw["brokerage_text"]) }
    var otherBrokerage: Double? { anyDouble(raw["other_brokerage"]) }
    var activateTime: String? { anyString(raw["activate_time"]) }
    /// 排序键：activate_time || created_time || update_time。
    var sortTime: String? {
        anyString(raw["activate_time"]) ?? anyString(raw["created_time"]) ?? anyString(raw["update_time"])
    }
}

/// 卡券订单（`kss.orderList` list 项）。
struct KsKssOrder: Identifiable {
    var id: String { anyString(raw["id"]) ?? UUID().uuidString }
    var raw: [String: Any]

    var orderSn: String? { anyString(raw["ordersn"]) }
    var status: Int? { anyInt(raw["status"]) }
    var statusText: String? { anyString(raw["status_text"]) }
    var goodsName: String? { anyString(raw["goods_name"]) }
    var rechargeInfo: String? { anyString(raw["recharge_info"]) }
    var payTimeText: String? { anyString(raw["pay_time_text"]) }
    var finishTimeText: String? { anyString(raw["finish_time_text"]) }
    var price: Double? { anyDouble(raw["price"]) }
    var commission: Double? { anyDouble(raw["commission"]) }
    var goodsId: Any? { raw["goods_id"] }
}

/// 提现账户（`api/admin/bank/user` list 项）。
struct KsBankAccount: Identifiable {
    var id: String { anyString(raw["id"]) ?? UUID().uuidString }
    var raw: [String: Any]

    /// 1 支付宝 / 2 银行卡 / 3 微信。
    var type: Int? { anyInt(raw["type"]) }
    var typeText: String {
        switch type {
        case 1: return "支付宝"
        case 2: return "银行卡"
        case 3: return "微信"
        default: return "—"
        }
    }
    var bankText: String? { anyString(raw["bank_text"]) }
    var couponNum: Int? { anyInt(raw["coupon_num"]) }
}

/// 提现记录（`api/admin/withdraw/user` list 项）。
struct KsWithdrawRecord: Identifiable {
    var id: String { anyString(raw["id"]) ?? UUID().uuidString }
    var raw: [String: Any]

    var updateTime: String? { anyString(raw["update_time"]) }
    var createdTime: String? { anyString(raw["created_time"]) }
    var typeText: String? { anyString(raw["type_text"]) }
    var realName: String? { anyString(raw["real_name"]) }
    var bankName: String? { anyString(raw["bank_name"]) }
    var cardNo: String? { anyString(raw["card_no"]) }
    var reason: String? { anyString(raw["reason"]) }
    var amount: String? { anyString(raw["amount"]) }
    var account: String? { anyString(raw["account"]) }
    var status: Int? { anyInt(raw["status"]) }
    var statusText: String? { anyString(raw["status_text"]) }
}

/// 资金变动记录（`api/admin/wallet/log` list 项）。
struct KsWalletRecord: Identifiable {
    var id: String { UUID().uuidString }
    var raw: [String: Any]

    var createTime: String? { anyString(raw["create_time"]) }
    var categoryText: String? { anyString(raw["category_text"]) }
    var wallet: String? { anyString(raw["wallet"]) }
    var before: String? { anyString(raw["before"]) }
    var after: String? { anyString(raw["after"]) }
}

/// 代理（`api/admin/adminUser` list 项）。
struct KsAgent: Identifiable {
    var id: String { anyString(raw["id"]) ?? UUID().uuidString }
    var raw: [String: Any]

    var createdTime: String? { anyString(raw["created_time"]) }
    var avatar: String? { anyString(raw["avatar"]) }
    var name: String? { anyString(raw["name"]) }
    var storeName: String? { anyString(raw["store_name"]) }
    var nickName: String? { anyString(raw["nick_name"]) }
    var mobile: String? { anyString(raw["mobile"]) }
    var distributionName: String? { anyString(raw["distribution_name"]) }
    var distributionId: String? { anyString(raw["distribution_id"]) }
    var brokerageDiff: String? { anyString(raw["brokerage_diff"]) }
}

/// 通知（`api/admin/notice/new/list` 与 `notice/list` 项）。
struct KsNotice: Identifiable {
    var id: String { anyString(raw["id"]) ?? UUID().uuidString }
    var raw: [String: Any]

    var title: String? { anyString(raw["title"]) }
    var createdDate: String? { anyString(raw["created_date"]) }
    var details: String? { anyString(raw["details"]) }
    var countdown: Int? { anyInt(raw["countdown"]) }
}

/// 我的店铺（`api/admin/store/show`）。
struct KsStore {
    var raw: [String: Any]

    var storeId: String? { anyString(raw["store_id"]) }
    var storeName: String? { anyString(raw["store_name"]) }
    var storeLogo: String? { anyString(raw["store_logo"]) }
    var brokerage: Int? { anyInt(raw["brokerage"]) }
    var autoAdded: Bool? { anyBool(raw["auto_added"]) }

    /// 店铺分享链接：HOME_URL + "/?s=" + store_id（分块原文）。
    var shareURL: String? {
        guard let storeId, !storeId.isEmpty else { return nil }
        return "https://ym1.ksjhaoka.com/?s=" + storeId
    }

    /// 邀请代理链接：HOME_URL + "/invite/?s=" + store_id（招募页分块原文）。
    var inviteURL: String? {
        guard let storeId, !storeId.isEmpty else { return nil }
        return "https://ym1.ksjhaoka.com/invite/?s=" + storeId
    }
}
