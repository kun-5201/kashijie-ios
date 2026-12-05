import Foundation

// MARK: - 模型（v1.0.0 脚手架）
//
// 接口与 JS 至今未看到（GAP_AUDIT.md §5），各页的真实字段一律未知，
// 因此这里只放页面结构需要的最小占位模型，不编字段、不编示例数据。
// 接口确认后，按实测响应体逐字段补齐，并把 GAP_AUDIT.md §5 对应条目
// 标成已确认。

/// 登录账号信息：用户信息接口确认前全部为 nil，界面显示“—”/“待接入”，
/// 不拿 2026-12-06 浏览器实测的单个账号数值（昵称 kun、店铺名
/// “甜蜜老张移动铺”、累积收益 90 元）当默认值写进 App——那是
/// 那个账号当时的实测值，不是 App 的数据（见 SPEC_DETAILS.md §0）。
struct AccountInfo {
    var nickname: String?
    var shopName: String?
    /// 累积收益（元）。
    var totalIncome: Double?
    /// 未结算（元）。
    var unsettledIncome: Double?
    /// 可提现（元）。
    var withdrawableIncome: Double?
}

/// 号卡 / 卡券商品：字段待接口确认后补。
struct KsProduct: Identifiable {
    let id = UUID()
}

/// 订单：字段待接口确认后补。
struct KsOrder: Identifiable {
    let id = UUID()
}

/// 佣金明细条目：字段待接口确认后补。
struct KsCommissionItem: Identifiable {
    let id = UUID()
}
