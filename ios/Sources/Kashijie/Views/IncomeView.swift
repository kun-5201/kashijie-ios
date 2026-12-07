import SwiftUI

/// 收入页 = 佣金明细（/pages/capital/brokerage，2026-12-07 JS 分块核对）。
///
/// - 三数来自 `POST api/admin/app/data`：
///   累积收益 = add_up_balance、推卡返佣（未结算）= freeze_balance、
///   代理返佣（未结算）= agent_freeze_balance、可提现（已结算）= account。
/// - 明细来自 `GET api/admin/brokerage/index`
///   {size:20, current:1, type, status, period, keyword}，
///   status：null 全部 / 1 已结算 / 0 未结算 / 2；
///   卡券来源走 `GET api/admin/brokerage/kss`（data 为数组，直接并进列表）。
/// - 翻页：`pagination.pages > current` 才 current++ 拉下一页。
@MainActor
struct IncomeView: View {
    @EnvironmentObject var appState: AppState
    @State private var numbers: KsIncomeNumbers?
    @State private var items: [KsCommissionItem] = []
    @State private var current = 1
    @State private var pages = 1
    @State private var statusFilter = 0 // 0 全部，1 已结算，2 未结算
    @State private var sourceFilter = 0 // 0 号卡，1 卡券
    @State private var keyword = ""
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 12) {
                    incomeCard(title: "累积收益", value: numbers?.addUpBalance)
                    incomeCard(title: "推卡返佣", value: numbers?.freezeBalance, sub: "未结算")
                    incomeCard(title: "代理返佣", value: numbers?.agentFreezeBalance, sub: "未结算")
                    incomeCard(title: "可提现", value: numbers?.account, sub: "已结算")
                }
                NavigationLink(destination: WithdrawView()) {
                    Text("提现")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)

                HStack {
                    Text("佣金明细")
                        .font(.headline)
                    Spacer()
                    Picker("来源", selection: $sourceFilter) {
                        Text("号卡").tag(0)
                        Text("卡券").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 130)
                    .onChange(of: sourceFilter) { _ in Task { await reload() } }
                }
                Picker("结算状态", selection: $statusFilter) {
                    Text("全部").tag(0)
                    Text("已结算").tag(1)
                    Text("未结算").tag(2)
                }
                .pickerStyle(.segmented)
                .onChange(of: statusFilter) { _ in Task { await reload() } }
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("搜索订单号、姓名", text: $keyword)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .onSubmit { Task { await reload() } }
                }
                .padding(10)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(10)

                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else if let errorMessage {
                    ErrorStateView(message: errorMessage) {
                        Task { await reload() }
                    }
                } else if items.isEmpty {
                    Text("暂无佣金记录")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                } else {
                    ForEach(items) { item in
                        CommissionRowView(item: item)
                    }
                    if current < pages {
                        Button(isLoadingMore ? "加载中…" : "加载更多") {
                            Task { await loadMore() }
                        }
                        .buttonStyle(.bordered)
                        .disabled(isLoadingMore)
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("收入")
        .navigationBarTitleDisplayMode(.inline)
        .task { await reload() }
        .refreshable { await reload() }
    }

    private func incomeCard(title: String, value: Double?, sub: String? = nil) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.footnote)
                .foregroundColor(.secondary)
            if let sub {
                Text("（\(sub)）")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            Text(moneyPlaceholder(value))
                .font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(10)
    }

    // MARK: - 接口

    private func reload() async {
        current = 1
        pages = 1
        items = []
        await loadNumbers()
        await loadList()
    }

    private func loadNumbers() async {
        do {
            numbers = KsIncomeNumbers(dict: try await KsAPI.brokerageData())
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func statusParam() -> Int? {
        switch statusFilter {
        case 1: return 1
        case 2: return 0
        default: return nil
        }
    }

    private func loadList() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            if sourceFilter == 1 {
                let list = try await KsAPI.kssBrokerage(params: [:])
                items = list.compactMap { anyDict($0) }.map { KsCommissionItem(raw: $0) }
                    .sorted { ($0.sortTime ?? "") > ($1.sortTime ?? "") }
                pages = 1
            } else {
                var params: [String: Any] = ["size": 20, "current": current]
                if let status = statusParam() { params["status"] = status }
                if !keyword.isEmpty { params["keyword"] = keyword }
                let data = try await KsAPI.brokerageList(params: params)
                items = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsCommissionItem(raw: $0) }
                pages = KsPagination(dict: anyDict(data["pagination"])).pages ?? 1
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadMore() async {
        guard current < pages else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        do {
            current += 1
            var params: [String: Any] = ["size": 20, "current": current]
            if let status = statusParam() { params["status"] = status }
            if !keyword.isEmpty { params["keyword"] = keyword }
            let data = try await KsAPI.brokerageList(params: params)
            let more = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsCommissionItem(raw: $0) }
            items.append(contentsOf: more)
            pages = KsPagination(dict: anyDict(data["pagination"])).pages ?? pages
        } catch {
            current -= 1
            appState.toast(error.localizedDescription)
        }
    }
}

/// 佣金明细行：头像名 + ID、姓名、订单号、结算状态、备注、金额、激活时间。
@MainActor
struct CommissionRowView: View {
    var item: KsCommissionItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    if let storeAdmin = item.storeAdminName {
                        Text(storeAdmin)
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }
                    Text("ID:" + item.id)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(amountText)
                        .font(.headline)
                        .foregroundColor(.red)
                    if let other = item.otherBrokerage, other > 0 {
                        Text("(+" + moneyText(other) + ")")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            if let adminName = item.adminName {
                Text(adminName)
                    .font(.subheadline)
            }
            HStack {
                Text(item.orderKindText)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                if let orderNo = item.orderNo {
                    Text(orderNo)
                        .font(.footnote)
                }
            }
            if let statusText = item.statusText {
                Text("结算状态：" + statusText)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            if let remark = item.remark, !remark.isEmpty, remark != "-" {
                Text("状态说明：" + stripHTML(remark))
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            if let time = item.activateTime {
                Text(time)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 8)
        Divider()
    }

    private var amountText: String {
        guard let value = item.brokerageText, !value.isEmpty else { return "—" }
        let number = item.brokerageValue ?? 0
        return (number >= 0 ? "+" : "") + value
    }
}
