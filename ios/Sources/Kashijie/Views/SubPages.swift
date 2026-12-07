import SwiftUI

// MARK: - 二级页面（v1.0.1：真实接口）
//
// 结构按 2026-12-06 用户手机浏览器登录实测 + 2026-12-07 JS 分块核对，
// 字段来源见 `site/FIELDS_MINED_2026-12-07.md`。

/// 订单管理（/pages/order/index）：号卡 / 卡券切换、筛选、搜索。
@MainActor
struct OrdersView: View {
    @EnvironmentObject var appState: AppState
    @State private var kind = 0
    @State private var searchText = ""
    @State private var statusFilter = ""
    @State private var sourceFilter = ""
    @State private var activateFilter = ""
    @State private var orders: [KsOrder] = []
    @State private var kssOrders: [KsKssOrder] = []
    @State private var totals: KsOrderTotal?
    @State private var kssStats: [String: Any] = [:]
    @State private var current = 1
    @State private var pages = 1
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selectedOrder: KsOrder?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("订单类型", selection: $kind) {
                Text("号卡").tag(0)
                Text("卡券").tag(1)
            }
            .pickerStyle(.segmented)
            .onChange(of: kind) { _ in Task { await reload() } }
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField(kind == 0 ? "搜索姓名、手机号、订单号" : "搜索订单号、充值账号", text: $searchText)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .onSubmit { Task { await reload() } }
            }
            .padding(10)
            .background(Color(.secondarySystemBackground))
            .cornerRadius(10)
            if kind == 0 {
                // 筛选：状态 / 来源 / 激活。
                HStack(spacing: 8) {
                    Picker("状态", selection: $statusFilter) {
                        Text("全部状态").tag("")
                        Text("待发货").tag("1")
                        Text("待审核").tag("7")
                        Text("已发货").tag("2")
                        Text("开卡失败").tag("9")
                    }
                    Picker("来源", selection: $sourceFilter) {
                        Text("全部来源").tag("")
                        Text("代理订单").tag("1")
                        Text("我的订单").tag("2")
                    }
                    Picker("激活", selection: $activateFilter) {
                        Text("全部").tag("")
                        Text("未激活").tag("0")
                        Text("已激活").tag("1")
                    }
                }
                .font(.footnote)
                .onChange(of: statusFilter) { _ in Task { await reload() } }
                .onChange(of: sourceFilter) { _ in Task { await reload() } }
                .onChange(of: activateFilter) { _ in Task { await reload() } }
                if let totals {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            totalChip("全部订单", totals.orderTotal)
                            totalChip("激活订单", totals.activateTotal)
                            totalChip("我的订单", totals.myOrderTotal)
                            totalChip("代理订单", totals.otherOrderTotal)
                            totalChip("未激活", totals.noActivateTotal)
                            totalChip("开卡失败", totals.loseOrderTotal)
                            totalChip("待审核", totals.waitOrderTotal)
                            totalChip("待发货", totals.shipmentOrderTotal)
                            totalChip("已发货", totals.shippedOrderTotal)
                        }
                    }
                }
            } else {
                Picker("状态", selection: $statusFilter) {
                    Text("全部状态").tag("")
                    Text("已到账").tag("3")
                    Text("充值中").tag("1")
                    Text("已退款").tag("5")
                }
                .pickerStyle(.segmented)
                .onChange(of: statusFilter) { _ in Task { await reload() } }
                HStack(spacing: 16) {
                    totalChip("销售额", kssAmount)
                    totalChip("总佣金", kssCommission)
                    totalChip("订单数", kssCount)
                }
            }
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if let errorMessage {
                ErrorStateView(message: errorMessage) {
                    Task { await reload() }
                }
            } else if kind == 0 {
                if orders.isEmpty {
                    Text("暂无订单")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                } else {
                    List {
                        ForEach(orders) { order in
                            Button {
                                selectedOrder = order
                            } label: {
                                OrderRowView(order: order, myStoreId: appState.auth.userInfo.flatMap { anyDict($0["store"]) }.flatMap { anyString($0["id"]) })
                            }
                            .buttonStyle(.plain)
                        }
                        if current < pages {
                            Button("加载更多") {
                                Task { await loadMore() }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .listStyle(.plain)
                }
            } else {
                if kssOrders.isEmpty {
                    Text("暂无卡券订单")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                } else {
                    List {
                        ForEach(kssOrders) { order in
                            KssOrderRowView(order: order)
                        }
                        if current < pages {
                            Button("加载更多") {
                                Task { await loadMore() }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            Spacer()
        }
        .padding()
        .navigationTitle("订单管理")
        .navigationBarTitleDisplayMode(.inline)
        .task { await reload() }
        .refreshable { await reload() }
        .sheet(item: $selectedOrder) { order in
            NavigationStack {
                OrderDetailView(order: order)
            }
        }
    }

    private func totalChip(_ title: String, _ value: Int?) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption).foregroundColor(.secondary)
            Text(value.map(String.init) ?? "—").font(.subheadline).fontWeight(.medium)
        }
    }

    private var kssAmount: Int? { anyInt(kssStats["amount"]) }
    private var kssCommission: Int? { anyInt(kssStats["commission"]) }
    private var kssCount: Int? { anyInt(kssStats["count"]) }

    // MARK: - 接口

    private func reload() async {
        current = 1
        pages = 1
        orders = []
        kssOrders = []
        await loadList()
        if kind == 0 { await loadTotals() }
    }

    private func orderParams() -> [String: Any] {
        let params: [String: Any] = [
            "current": current, "size": 10, "keyword": searchText,
            "status": statusFilter, "source": sourceFilter,
            "is_activate": activateFilter, "goods_id": "", "is_mobile": true,
        ]
        return params
    }

    private func loadList() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            if kind == 0 {
                let data = try await KsAPI.orderList(params: orderParams())
                orders = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsOrder(raw: $0) }
                pages = KsPagination(dict: anyDict(data["pagination"])).pages ?? 1
            } else {
                var params: [String: Any] = ["current": current, "size": 10]
                if !searchText.isEmpty { params["keyword"] = searchText }
                if !statusFilter.isEmpty { params["status"] = statusFilter }
                let data = try await KsAPI.kssOrderList(params: params)
                kssOrders = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsKssOrder(raw: $0) }
                kssStats = anyDict(data["stats"]) ?? [:]
                pages = KsPagination(dict: anyDict(data["pagination"])).pages ?? 1
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadTotals() async {
        do {
            totals = KsOrderTotal(dict: try await KsAPI.orderTotal(params: orderParams()))
        } catch {
            // 统计失败不挡列表。
        }
    }

    private func loadMore() async {
        guard current < pages else { return }
        current += 1
        do {
            if kind == 0 {
                let data = try await KsAPI.orderList(params: orderParams())
                let more = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsOrder(raw: $0) }
                orders.append(contentsOf: more)
                pages = KsPagination(dict: anyDict(data["pagination"])).pages ?? pages
            } else {
                var params: [String: Any] = ["current": current, "size": 10]
                if !searchText.isEmpty { params["keyword"] = searchText }
                if !statusFilter.isEmpty { params["status"] = statusFilter }
                let data = try await KsAPI.kssOrderList(params: params)
                let more = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsKssOrder(raw: $0) }
                kssOrders.append(contentsOf: more)
                pages = KsPagination(dict: anyDict(data["pagination"])).pages ?? pages
            }
        } catch {
            current -= 1
            appState.toast(error.localizedDescription)
        }
    }
}

/// 号卡订单行。
@MainActor
struct OrderRowView: View {
    var order: KsOrder
    var myStoreId: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(order.goodsText ?? order.goodsIds ?? "—")
                .font(.subheadline)
                .fontWeight(.medium)
            HStack {
                Text("订单号：" + (order.orderNo ?? "—"))
                    .font(.footnote)
                Spacer()
                Text(order.sourceText(myStoreId: myStoreId))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            HStack {
                Text("订单状态：" + (order.statusText ?? "—"))
                    .font(.footnote)
                Spacer()
                Text("激活状态：" + (order.activateText ?? "—"))
                    .font(.footnote)
            }
            Text("收件人：" + (order.consignee ?? "—"))
                .font(.footnote)
                .foregroundColor(.secondary)
            if let reason = order.reason, !reason.isEmpty {
                Text((order.status == 9 ? "失败原因：" : "审核状态：") + stripHTML(reason))
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 6)
    }
}

/// 卡券订单行。
@MainActor
struct KssOrderRowView: View {
    var order: KsKssOrder

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(order.goodsName ?? "—")
                .font(.subheadline)
                .fontWeight(.medium)
            Text("订单号：" + (order.orderSn ?? "—"))
                .font(.footnote)
            Text("充值账号：" + (order.rechargeInfo ?? "—"))
                .font(.footnote)
                .foregroundColor(.secondary)
            HStack {
                Text(order.statusText ?? "—")
                    .font(.footnote)
                Spacer()
                Text("实付：¥" + moneyText(order.price))
                    .font(.footnote)
                Text("返佣：¥" + moneyText(order.commission))
                    .font(.footnote)
                    .foregroundColor(.red)
            }
            HStack {
                Text("付款时间：" + (order.payTimeText ?? "—"))
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Text("到账时间：" + (order.finishTimeText ?? "—"))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 6)
    }
}

/// 订单详情（/pages/order/show）。
@MainActor
struct OrderDetailView: View {
    @EnvironmentObject var appState: AppState
    var order: KsOrder
    @State private var detail: KsOrderDetail?
    @State private var express: [[String: Any]] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var labelText = ""
    @State private var isEditingLabel = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else if let errorMessage {
                    ErrorStateView(message: errorMessage) {
                        Task { await load() }
                    }
                } else if let detail {
                    if let img = detail.goodsImage {
                        productImage(urlString: img, width: 120, height: 120)
                    }
                    Text(detail.goodsIds ?? order.goodsIds ?? "—")
                        .font(.headline)
                    detailRow("订单备注", detail.label ?? "—")
                    if isEditingLabel {
                        HStack {
                            TextField("备注", text: $labelText)
                                .textFieldStyle(.roundedBorder)
                            Button("保存") {
                                Task { await saveLabel() }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    } else {
                        Button("修改备注") { labelText = detail.label ?? ""; isEditingLabel = true }
                            .font(.footnote)
                    }
                    detailRow("订单状态", detail.statusText ?? "—")
                    detailRow("激活状态", detail.activateText ?? "—")
                    detailRow("推广人", detail.adminName ?? "—")
                    detailRow("收件人", detail.consignee ?? "—")
                    detailRow("手机号", detail.phone ?? "—")
                    detailRow("身份信息", detail.idCardNo ?? "—")
                    detailRow("详细地址", detail.address.isEmpty ? "—" : detail.address)
                    detailRow("订单号", detail.orderNo ?? "—")
                    detailRow("物流公司", detail.waybillFirm ?? "—")
                    detailRow("快递单号", detail.waybillNo ?? "—")
                    detailRow("新卡号码", detail.optionPhone ?? "—")
                    if let latest = detail.latestDynamic, !latest.isEmpty {
                        detailRow("最新动态", latest)
                        if let link = detail.dynamicLink, let url = URL(string: link) {
                            Link("打开激活链接", destination: url)
                                .font(.footnote)
                        }
                    }
                    detailRow("更新时间", detail.updateTime ?? "—")
                    if !express.isEmpty {
                        Text("物流轨迹")
                            .font(.headline)
                        ForEach(Array(express.enumerated()), id: \.offset) { _, step in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(anyString(step["desc"]) ?? "—")
                                    .font(.footnote)
                                Text(anyString(step["time"]) ?? "")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("订单详情")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .font(.footnote)
                .foregroundColor(.secondary)
                .frame(width: 80, alignment: .leading)
            Text(value)
                .font(.footnote)
            Spacer()
        }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            guard let id = order.raw["id"] else {
                errorMessage = "订单缺少 id"
                return
            }
            detail = KsOrderDetail(raw: try await KsAPI.orderShow(id: id))
            if let orderNo = detail?.orderNo, !(detail?.waybillNo ?? "").isEmpty {
                let list = try await KsAPI.orderExpress(orderNo: orderNo)
                express = list.compactMap { anyDict($0) }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveLabel() async {
        guard let id = order.raw["id"] else { return }
        do {
            try await KsAPI.orderLabel(id: id, label: labelText)
            isEditingLabel = false
            await load()
        } catch {
            appState.toast(error.localizedDescription)
        }
    }
}

/// 近期收入（/pages/capital/dashboard）：7 天统计、折线图、订单统计。
///
/// - 三数来自 `POST api/admin/index` {kind}：year_balance / month_freeze_balance /
///   month_balance；income_meta {has_history, max_amount, max_date}。
/// - 图表来自 `POST api/admin/index/dashboard` {kind} 或 {select_time, kind}：
///   list.order_h5（订单统计图）、data.list_h5 / listh5_7 / listh5_183（收入图，
///   7天/30天/半年）；半年档调 `POST api/admin/my/dashboard30` 取 listh5_183。
/// - 图表对象按 qiun 图表库常规形状 {categories, series:[{name,data}]} 理解，
///   读不到就只显示能读到的部分，不编数据。
@MainActor
struct DashboardView: View {
    @EnvironmentObject var appState: AppState
    @State private var range = 0 // 0=7天，1=30天，2=半年
    @State private var numbers: KsIncomeNumbers?
    @State private var incomeMeta: [String: Any] = [:]
    @State private var incomeChart: [String: Any] = [:]
    @State private var orderChart: [String: Any] = [:]
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Picker("时间", selection: $range) {
                    Text("7天").tag(0)
                    Text("30天").tag(1)
                    Text("半年").tag(2)
                }
                .pickerStyle(.segmented)
                .onChange(of: range) { _ in Task { await load() } }

                Text("收入统计")
                    .font(.headline)
                HStack(spacing: 12) {
                    statCard(title: "累积收益（预估）", value: numbers?.yearBalance)
                    statCard(title: "待结算（预估）", value: numbers?.monthFreezeBalance)
                    statCard(title: "已结算收益", value: numbers?.monthBalance)
                }
                if let maxAmount = anyDouble(incomeMeta["max_amount"]), maxAmount > 0 {
                    Text("单日最高 \(moneyPlaceholder(maxAmount))（\(anyString(incomeMeta["max_date"]) ?? "")）")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }

                Text("收入趋势")
                    .font(.headline)
                chartList(incomeChart)

                Text("订单统计")
                    .font(.headline)
                chartList(orderChart)

                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else if let errorMessage {
                    ErrorStateView(message: errorMessage) {
                        Task { await load() }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("近期收入")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func statCard(title: String, value: Double?) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.footnote)
                .foregroundColor(.secondary)
            Text(moneyPlaceholder(value))
                .font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(10)
    }

    /// 图表对象 {categories, series:[{name,data}]} 按日期-数值列表显示。
    private func chartList(_ chart: [String: Any]) -> some View {
        let categories = (anyArray(chart["categories"]) ?? []).compactMap { anyString($0) }
        let series = (anyArray(chart["series"]) ?? []).compactMap { anyDict($0) }
        let values: [Double] = series.first.flatMap { anyArray($0["data"]) }?.compactMap { anyDouble($0) } ?? []
        if categories.isEmpty || values.isEmpty {
            return AnyView(
                Text("暂无图表数据")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
            )
        }
        return AnyView(
            VStack(spacing: 6) {
                ForEach(Array(zip(categories, values).enumerated()), id: \.offset) { _, pair in
                    HStack {
                        Text(pair.0).font(.footnote)
                        Spacer()
                        Text(moneyText(pair.1)).font(.footnote).fontWeight(.medium)
                    }
                }
            }
        )
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let indexData = try await KsAPI.indexDashboard(kind: "haoka")
            numbers = KsIncomeNumbers(dict: indexData)
            incomeMeta = anyDict(indexData["income_meta"]) ?? [:]
            switch range {
            case 0:
                incomeChart = anyDict(indexData["listh5_7"]) ?? [:]
            case 1:
                incomeChart = anyDict(indexData["list_h5"]) ?? [:]
            default:
                let data30 = try await KsAPI.dashboard30()
                incomeChart = anyDict(data30["listh5_183"]) ?? [:]
            }
            let orderData = try await KsAPI.dashboardOrder(params: ["kind": "haoka"])
            orderChart = anyDict(orderData["order_h5"]) ?? [:]
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - 提现（/pages/capital/withdraw/index）
//
// - 账户与余额来自 `POST api/admin/bank/user`：
//   balance（可提现）、freeze_balance（待结算）、total_balance（累计）、
//   list[]（已绑定账户）、bank_id（默认选中账户）、
//   alpay_now_month_coupon_num / bank_now_month_coupon_num /
//   wechat_now_month_coupon_num（本月各渠道免税券张数）。
// - 提交 `POST api/admin/withdraw/add` {bank_id, amount}：
//   amount 必须是正整数，≥1 且 ≤balance；成功后清空金额并刷新。
// - 扣税规则（分块原文）：对应渠道本月有免税券就不扣税，否则扣 10%
//   （到账 newbalance = amount × 0.9，扣税 othernewbalance = amount × 0.1）。
// - 绑定新账户要身份证正反面照片 + 预留手机号 + 图形验证码 + 人脸核验，
//   v1.0.1 只展示已绑定账户，不做新增流程。
@MainActor
struct WithdrawView: View {
    @EnvironmentObject var appState: AppState
    @State private var bankData: [String: Any] = [:]
    @State private var accounts: [KsBankAccount] = []
    @State private var selectedAccountId: String?
    @State private var amountText = ""
    @State private var isLoading = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var successMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 12) {
                    statCard(title: "可提现金额", value: anyDouble(bankData["balance"]))
                    statCard(title: "待结算金额", value: anyDouble(bankData["freeze_balance"]))
                    statCard(title: "累计金额", value: anyDouble(bankData["total_balance"]))
                }
                Text("提现到")
                    .font(.headline)
                if accounts.isEmpty {
                    Text("暂无已绑定提现账户")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                } else {
                    ForEach(accounts) { account in
                        Button {
                            selectedAccountId = account.id
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(account.typeText)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    Text(account.bankText ?? "—")
                                        .font(.footnote)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                if selectedAccountId == account.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.accentColor)
                                }
                            }
                            .padding(12)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }
                }
                NavigationLink(destination: WithdrawAccountView(accounts: accounts)) {
                    Text("管理提现账户")
                        .font(.footnote)
                }
                Text("提现金额")
                    .font(.headline)
                TextField("请输入提现金额（整数，≥1元）", text: $amountText)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                if let amount = Int(amountText), amount > 0 {
                    let taxFree = selectedAccount.map { account in
                        switch account.type {
                        case 1: return (anyInt(bankData["alpay_now_month_coupon_num"]) ?? 0) > 0
                        case 2: return (anyInt(bankData["bank_now_month_coupon_num"]) ?? 0) > 0
                        case 3: return (anyInt(bankData["wechat_now_month_coupon_num"]) ?? 0) > 0
                        default: return false
                        }
                    } ?? false
                    let tax = taxFree ? 0 : Double(amount) * 0.1
                    let arrival = Double(amount) - tax
                    Text("扣税：¥\(String(format: "%.2f", tax))　预计到账：¥\(String(format: "%.2f", arrival))" + (taxFree ? "（本月有免税券，不扣税）" : ""))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                Button(isSubmitting ? "提交中…" : "确认提现") {
                    Task { await submit() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isSubmitting)
                .frame(maxWidth: .infinity)
                if let successMessage {
                    Text(successMessage)
                        .font(.footnote)
                        .foregroundColor(.green)
                }
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else if let errorMessage {
                    ErrorStateView(message: errorMessage) {
                        Task { await load() }
                    }
                }
                NavigationLink(destination: WithdrawLogView()) {
                    Text("提现记录 / 资金变动")
                        .font(.footnote)
                }
            }
            .padding()
        }
        .navigationTitle("提现")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private var selectedAccount: KsBankAccount? {
        accounts.first { $0.id == selectedAccountId }
    }

    private func statCard(title: String, value: Double?) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.footnote)
                .foregroundColor(.secondary)
            Text(moneyPlaceholder(value))
                .font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(10)
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let data = try await KsAPI.bankUser()
            bankData = data
            accounts = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsBankAccount(raw: $0) }
            if selectedAccountId == nil {
                selectedAccountId = anyString(data["bank_id"]) ?? accounts.first?.id
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func submit() async {
        guard let amount = Int(amountText), amount >= 1 else {
            appState.toast("请输入金额")
            return
        }
        guard amount > 0, amount <= Int(anyDouble(bankData["balance"]) ?? 0) else {
            appState.toast("最多可以提现\(Int(anyDouble(bankData["balance"]) ?? 0))元")
            return
        }
        guard let bankId = selectedAccountId else {
            appState.toast("请选择提现账户")
            return
        }
        isSubmitting = true
        defer { isSubmitting = false }
        do {
            try await KsAPI.withdrawAdd(amount: String(amount), bankId: bankId)
            amountText = ""
            successMessage = "提现申请已提交"
            await load()
        } catch {
            appState.toast(error.localizedDescription)
        }
    }
}

/// 提现账户管理：只展示已绑定账户。
/// 绑定新账户要身份证正反面照片 + 预留手机号 + 图形验证码 + 人脸核验，
/// v1.0.1 不做新增流程，请在卡世界站内页办理。
@MainActor
struct WithdrawAccountView: View {
    var accounts: [KsBankAccount]

    var body: some View {
        List {
            if accounts.isEmpty {
                Text("暂无已绑定提现账户")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            } else {
                ForEach(accounts) { account in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(account.typeText)
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Text(account.bankText ?? "—")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                        if let coupon = account.couponNum, coupon > 0 {
                            Text("本月免税券 \(coupon) 张")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            Section {
                Text("绑定新账户需上传身份证正反面照片、填写预留手机号、图形验证码并通过人脸核验，v1.0.1 暂不提供新增流程，请在卡世界站内页办理。")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle("提现账户")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 提现记录 / 资金变动（/pages/capital/withdraw/list）。
@MainActor
struct WithdrawLogView: View {
    @State private var kind = 0
    @State private var withdrawRecords: [KsWithdrawRecord] = []
    @State private var walletRecords: [KsWalletRecord] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 16) {
            Picker("记录类型", selection: $kind) {
                Text("提现记录").tag(0)
                Text("资金变动").tag(1)
            }
            .pickerStyle(.segmented)
            .onChange(of: kind) { _ in Task { await load() } }
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if let errorMessage {
                ErrorStateView(message: errorMessage) {
                    Task { await load() }
                }
            } else if kind == 0 {
                if withdrawRecords.isEmpty {
                    Text("暂无提现记录")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                } else {
                    List {
                        ForEach(withdrawRecords) { record in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(record.typeText ?? "—")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    Spacer()
                                    Text(record.statusText ?? "—")
                                        .font(.footnote)
                                }
                                Text("提现金额：¥" + (record.amount ?? "—"))
                                    .font(.footnote)
                                Text("到账金额：¥" + (record.account ?? "—"))
                                    .font(.footnote)
                                Text(accountLine(record))
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                                if let reason = record.reason, !reason.isEmpty {
                                    Text("原因：" + reason)
                                        .font(.footnote)
                                        .foregroundColor(.secondary)
                                }
                                Text((record.createdTime ?? "") + "　" + (record.updateTime ?? ""))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .listStyle(.plain)
                }
            } else {
                if walletRecords.isEmpty {
                    Text("暂无资金变动")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                } else {
                    List {
                        ForEach(walletRecords) { record in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(record.categoryText ?? "—")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    Spacer()
                                    Text(walletSignedText(record.wallet))
                                        .font(.footnote)
                                        .fontWeight(.medium)
                                        .foregroundColor(.red)
                                }
                                Text("变动前：¥" + (record.before ?? "—") + "　变动后：¥" + (record.after ?? "—"))
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                                Text(record.createTime ?? "")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            Spacer()
        }
        .padding()
        .navigationTitle("提现记录")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    /// 提现账户行：姓名 + 开户行 + 卡号，缺失的段直接省掉。
    private func accountLine(_ record: KsWithdrawRecord) -> String {
        [record.realName, record.bankName, record.cardNo]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: "　")
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            if kind == 0 {
                let data = try await KsAPI.withdrawLog(params: [:])
                withdrawRecords = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsWithdrawRecord(raw: $0) }
            } else {
                let data = try await KsAPI.walletLog(params: [:])
                walletRecords = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsWalletRecord(raw: $0) }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// 代理管理（/pages/user/agent）：代理数据 + 代理列表 + 新增代理。
@MainActor
struct AgentManageView: View {
    @EnvironmentObject var appState: AppState
    @State private var agentData: [String: Any] = [:]
    @State private var agents: [KsAgent] = []
    @State private var searchText = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showAdd = false
    @State private var addName = ""
    @State private var addNickName = ""
    @State private var addMobile = ""
    @State private var addPassword = ""
    @State private var addBrokerage = 10

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                statCard(title: "代理总数", value: anyInt(agentData["total_agent_number"]))
                statCard(title: "代理订单数", value: anyInt(agentData["total_agent_order_number"]))
                statCard(title: "待结算", value: anyDouble(agentData["month_freeze_balance"]))
                statCard(title: "已结算", value: anyDouble(agentData["month_balance"]))
            }
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("搜索代理姓名、手机号", text: $searchText)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .onSubmit { Task { await load() } }
            }
            .padding(10)
            .background(Color(.secondarySystemBackground))
            .cornerRadius(10)
            Button("新增代理") { showAdd = true }
                .buttonStyle(.borderedProminent)
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if let errorMessage {
                ErrorStateView(message: errorMessage) {
                    Task { await load() }
                }
            } else if agents.isEmpty {
                Text("暂无代理")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
            } else {
                List {
                    ForEach(agents) { agent in
                        AgentRowView(agent: agent)
                    }
                }
                .listStyle(.plain)
            }
            Spacer()
        }
        .padding()
        .navigationTitle("代理管理")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $showAdd) {
            NavigationStack {
                Form {
                    Section("新增代理") {
                        TextField("姓名", text: $addName)
                        TextField("真实名字", text: $addNickName)
                        TextField("手机号", text: $addMobile)
                            .keyboardType(.phonePad)
                        SecureField("登录密码", text: $addPassword)
                        Stepper("收取佣金：\(addBrokerage) 元", value: $addBrokerage, in: 0...50)
                    }
                    Button("提交") {
                        Task { await addAgent() }
                    }
                }
                .navigationTitle("新增代理")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { showAdd = false }
                    }
                }
            }
        }
    }

    private func statCard(title: String, value: Int?) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.footnote)
                .foregroundColor(.secondary)
            Text(value.map(String.init) ?? "—")
                .font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(10)
    }

    private func statCard(title: String, value: Double?) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.footnote)
                .foregroundColor(.secondary)
            Text(moneyPlaceholder(value))
                .font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(10)
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            agentData = try await KsAPI.agentData()
            let data = try await KsAPI.agentList(params: ["keyword": searchText])
            agents = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsAgent(raw: $0) }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func addAgent() async {
        guard !addNickName.isEmpty, !addMobile.isEmpty, !addPassword.isEmpty else {
            appState.toast("请填写姓名、手机号和密码")
            return
        }
        do {
            try await KsAPI.addAgent(params: [
                "name": addName, "nick_name": addNickName, "mobile": addMobile,
                "password": addPassword, "brokerage": addBrokerage, "status": 1,
            ])
            showAdd = false
            addName = ""; addNickName = ""; addMobile = ""; addPassword = ""; addBrokerage = 10
            await load()
        } catch {
            appState.toast(error.localizedDescription)
        }
    }
}

/// 代理行：头像、姓名、店铺名、昵称、手机号、归属、佣金差。
@MainActor
struct AgentRowView: View {
    var agent: KsAgent

    var body: some View {
        HStack(spacing: 12) {
            productImage(urlString: agent.avatar, width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(agent.name ?? agent.nickName ?? "—")
                    .font(.subheadline)
                    .fontWeight(.medium)
                if let storeName = agent.storeName {
                    Text(storeName)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                Text((agent.mobile ?? "") + (agent.distributionName.map { "　归属：" + $0 } ?? ""))
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("加入时间：" + (agent.createdTime ?? "—"))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            if let diff = agent.brokerageDiff {
                Text("佣金差 \(diff)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

/// 我的店铺（/pages/user/store）：店铺信息 + 进入商城。
@MainActor
struct StoreView: View {
    @State private var store: KsStore?
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else if let errorMessage {
                    ErrorStateView(message: errorMessage) {
                        Task { await load() }
                    }
                } else if let store {
                    if let logo = store.storeLogo {
                        productImage(urlString: logo, width: 72, height: 72)
                    }
                    Text(store.storeName ?? "—")
                        .font(.headline)
                    detailRow("店铺 ID", store.storeId ?? "—")
                    detailRow("默认佣金差", store.brokerage.map { "\($0) 元" } ?? "—")
                    detailRow("自动加价", (store.autoAdded ?? false) ? "已开启" : "未开启")
                    if let link = store.shareURL, let url = URL(string: link) {
                        Link("进入商城", destination: url)
                            .font(.subheadline)
                    }
                    NavigationLink(destination: StoreShareView(store: store)) {
                        Text("店铺分享")
                    }
                    .buttonStyle(.bordered)
                    NavigationLink(destination: RecruitView(store: store)) {
                        Text("邀请代理")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()
        }
        .navigationTitle("我的店铺")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.footnote)
                .foregroundColor(.secondary)
                .frame(width: 100, alignment: .leading)
            Text(value)
                .font(.footnote)
            Spacer()
        }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            store = KsStore(raw: try await KsAPI.myStore())
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// 店铺分享（/pages/user/store_share）：分享链接 + 店铺海报。
@MainActor
struct StoreShareView: View {
    @EnvironmentObject var appState: AppState
    var store: KsStore? = nil
    @State private var loadedStore: KsStore?
    @State private var posters: [String] = []
    @State private var isGenerating = false
    @State private var isLoadingStore = false
    @State private var errorMessage: String?

    private var effectiveStore: KsStore? { store ?? loadedStore }

    var body: some View {
        ScrollView {
            if let store = effectiveStore {
                VStack(alignment: .leading, spacing: 20) {
                    Text("店铺分享链接")
                        .font(.headline)
                    if let link = store.shareURL {
                        Text(link)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                        Button("复制链接") {
                            UIPasteboard.general.string = link
                            appState.toast("复制成功")
                        }
                        .buttonStyle(.bordered)
                    }
                    Text("店铺海报")
                        .font(.headline)
                    if posters.isEmpty {
                        Text("暂无海报")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(Array(posters.enumerated()), id: \.offset) { _, poster in
                            productImage(urlString: poster, width: 200, height: 320)
                        }
                    }
                    Button(isGenerating ? "生成中…" : "一键生成海报") {
                        Task { await generatePoster() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isGenerating)
                }
                .padding()
            } else if isLoadingStore {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding()
            } else if let errorMessage {
                ErrorStateView(message: errorMessage) {
                    Task { await loadStore() }
                }
                .padding()
            }
        }
        .navigationTitle("店铺分享")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            posters = (appState.auth.userInfo?["store_poster"] as? [Any] ?? []).compactMap { anyString($0) }
            if store == nil { await loadStore() }
        }
    }

    private func loadStore() async {
        isLoadingStore = true
        errorMessage = nil
        defer { isLoadingStore = false }
        do {
            loadedStore = KsStore(raw: try await KsAPI.myStore())
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func generatePoster() async {
        isGenerating = true
        defer { isGenerating = false }
        do {
            _ = try await KsAPI.storePoster(params: ["type": 2])
            // 海报生成后重新拉用户信息，store_poster 会更新。
            if let info = try? await KsAPI.userInfo() {
                appState.auth.updateUserInfo(info)
                posters = (info["store_poster"] as? [Any] ?? []).compactMap { anyString($0) }
            }
        } catch {
            appState.toast(error.localizedDescription)
        }
    }
}

/// 邀请代理（/pages/user/recruit）：邀请链接 + 默认佣金差 + 招募海报。
@MainActor
struct RecruitView: View {
    @EnvironmentObject var appState: AppState
    var store: KsStore? = nil
    @State private var loadedStore: KsStore?
    @State private var brokerageText = ""
    @State private var posters: [String] = []
    @State private var isGenerating = false
    @State private var isSaving = false
    @State private var isLoadingStore = false
    @State private var errorMessage: String?

    private var effectiveStore: KsStore? { store ?? loadedStore }

    var body: some View {
        ScrollView {
            if let store = effectiveStore {
                VStack(alignment: .leading, spacing: 20) {
                    Text("邀请链接")
                        .font(.headline)
                    if let link = store.inviteURL {
                        Text(link)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                        Button("复制链接") {
                            UIPasteboard.general.string = link
                            appState.toast("复制成功")
                        }
                        .buttonStyle(.bordered)
                        Button("复制抖音口令链接") {
                            UIPasteboard.general.string = "https://ym6.ksjhaoka.com/invite/?s=" + (store.storeId ?? "")
                            appState.toast("复制成功")
                        }
                        .buttonStyle(.bordered)
                    }
                    Text("默认佣金差")
                        .font(.headline)
                    HStack {
                        TextField("佣金差（0–50 整数）", text: $brokerageText)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                        Button(isSaving ? "保存中…" : "保存") {
                            Task { await saveBrokerage() }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isSaving)
                    }
                    Text("招募海报")
                        .font(.headline)
                    if posters.isEmpty {
                        Text("暂无海报")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(Array(posters.enumerated()), id: \.offset) { _, poster in
                            productImage(urlString: poster, width: 200, height: 320)
                        }
                    }
                    Button(isGenerating ? "生成中…" : "一键生成海报") {
                        Task { await generatePoster() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isGenerating)
                }
                .padding()
            } else if isLoadingStore {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding()
            } else if let errorMessage {
                ErrorStateView(message: errorMessage) {
                    Task { await loadStore() }
                }
                .padding()
            }
        }
        .navigationTitle("邀请代理")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if let store = effectiveStore {
                brokerageText = store.brokerage.map(String.init) ?? ""
            }
            posters = (appState.auth.userInfo?["poster"] as? [Any] ?? []).compactMap { anyString($0) }
            if store == nil { await loadStore() }
        }
        .onChange(of: loadedStore?.brokerage) { newValue in
            if let newValue { brokerageText = String(newValue) }
        }
    }

    private func loadStore() async {
        isLoadingStore = true
        errorMessage = nil
        defer { isLoadingStore = false }
        do {
            loadedStore = KsStore(raw: try await KsAPI.myStore())
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveBrokerage() async {
        guard let value = Int(brokerageText), value >= 0, value <= 50 else {
            appState.toast("佣金差必须是 0–50 的整数")
            return
        }
        isSaving = true
        defer { isSaving = false }
        do {
            try await KsAPI.storeField(field: "brokerage", value: value)
            appState.toast("保存成功")
        } catch {
            appState.toast(error.localizedDescription)
        }
    }

    private func generatePoster() async {
        isGenerating = true
        defer { isGenerating = false }
        do {
            _ = try await KsAPI.storePoster(params: ["type": 1])
            if let info = try? await KsAPI.userInfo() {
                appState.auth.updateUserInfo(info)
                posters = (info["poster"] as? [Any] ?? []).compactMap { anyString($0) }
            }
        } catch {
            appState.toast(error.localizedDescription)
        }
    }
}

/// 商品详情（/pages/goods/details）：海报 + 推广链接 + AI 文案。
@MainActor
struct GoodsDetailView: View {
    @EnvironmentObject var appState: AppState
    var product: KsProduct
    @State private var posters: [String] = []
    @State private var libraryText = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let img = product.mainImage {
                    productImage(urlString: img, width: 120, height: 120)
                }
                Text(product.shortName ?? product.name ?? "—")
                    .font(.headline)
                if let commission = product.commission {
                    Text("结算规则：" + stripHTML(commission))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                if let seoURL = product.seoURL(storeId: storeId) {
                    Text("推广链接")
                        .font(.headline)
                    Text(seoURL.absoluteString)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    Button("复制推广链接") {
                        UIPasteboard.general.string = seoURL.absoluteString
                        appState.toast("复制成功")
                    }
                    .buttonStyle(.bordered)
                }
                Text("商品海报")
                    .font(.headline)
                if isLoading {
                    ProgressView()
                } else if let errorMessage {
                    ErrorStateView(message: errorMessage) {
                        Task { await load() }
                    }
                } else if posters.isEmpty {
                    Text("暂无海报")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                } else {
                    ForEach(Array(posters.enumerated()), id: \.offset) { _, poster in
                        productImage(urlString: poster, width: 200, height: 320)
                    }
                }
                Button("一键生成海报") {
                    Task { await generatePoster() }
                }
                .buttonStyle(.borderedProminent)
                Text("AI 推广文案")
                    .font(.headline)
                if libraryText.isEmpty {
                    Text("暂无文案")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                } else {
                    Text(libraryText)
                        .font(.footnote)
                }
                Button("换一换文案") {
                    Task { await loadLibrary() }
                }
                .buttonStyle(.bordered)
            }
            .padding()
        }
        .navigationTitle("商品详情")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await load()
            await loadLibrary()
        }
    }

    private var storeId: String? {
        appState.auth.userInfo.flatMap { anyDict($0["store"]) }.flatMap { anyString($0["id"]) }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let data = try await KsAPI.goodsDetails(id: product.goodsId)
            posters = (anyArray(data["poster"]) ?? []).compactMap { anyString($0) }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func generatePoster() async {
        do {
            let data = try await KsAPI.goodsPoster(id: product.goodsId)
            let urls = (anyArray(data["poster"]) ?? []).compactMap { anyString($0) }
            if !urls.isEmpty { posters = urls }
            appState.toast("海报已生成")
        } catch {
            appState.toast(error.localizedDescription)
        }
    }

    private func loadLibrary() async {
        do {
            // data 是文案字符串（分块注释原文）；防御性处理 dict/数组形状。
            let result = try await KsAPI.goodsLibrary()
            if let text = anyString(result), !text.isEmpty {
                libraryText = text
            } else if let dict = anyDict(result),
                      let text = anyString(dict["content"]) ?? anyString(dict["text"]) ?? anyString(dict["library"]) {
                libraryText = text
            } else if let first = (anyArray(result) ?? []).compactMap({ anyDict($0) }).first,
                      let text = anyString(first["content"]) ?? anyString(first["text"]) {
                libraryText = text
            }
        } catch {
            // 文案失败不挡页面。
        }
    }
}

/// 修改密码：接口 `POST api/admin/users/reset/password` 的参数名未在分块中确认，
/// v1.0.1 暂不提供修改流程，请在卡世界站内页办理。
@MainActor
struct ChangePasswordView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("修改密码接口参数未确认")
                .font(.headline)
            Text("修改密码接口（api/admin/users/reset/password）的提交参数未在站方 JS 分块中确认，v1.0.1 暂不提供修改流程，请在卡世界站内页办理。")
                .font(.footnote)
                .foregroundColor(.secondary)
            Spacer()
        }
        .padding()
        .navigationTitle("修改密码")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 更换手机号：接口 `POST api/admin/mobile/edit` 的参数名未在分块中确认，
/// v1.0.1 暂不提供更换流程，请在卡世界站内页办理。
@MainActor
struct ChangePhoneView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("更换手机号接口参数未确认")
                .font(.headline)
            Text("更换手机号接口（api/admin/mobile/edit）的提交参数未在站方 JS 分块中确认，v1.0.1 暂不提供更换流程，请在卡世界站内页办理。")
                .font(.footnote)
                .foregroundColor(.secondary)
            Spacer()
        }
        .padding()
        .navigationTitle("更换手机号")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 关于 / 设置页（/pages/user/about）：退出登录走本地清登录态。
///
/// 注意：站方 H5 的退出登录不调接口，只清本地 token/isLogin/userInfo；
/// `api/admin/user/logoff` 是注销账号接口，退出时绝不能调。
/// 注销账号要走短信验证码核验流程（mobile/logoff/captcha + logoff/verify），
/// 参数未完全确认，v1.0.1 暂不提供注销流程。
@MainActor
struct AboutView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        List {
            Section("账号") {
                NavigationLink(destination: ChangePasswordView()) {
                    Text("修改密码")
                }
                NavigationLink(destination: ChangePhoneView()) {
                    Text("更换手机号")
                }
            }
            Section {
                Button("退出登录", role: .destructive) {
                    Task { await appState.logout() }
                }
                Text("注销账号需短信验证码核验，接口参数未完全确认，v1.0.1 暂不提供注销流程，请在卡世界站内页办理。")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle("关于")
        .navigationBarTitleDisplayMode(.inline)
    }
}
