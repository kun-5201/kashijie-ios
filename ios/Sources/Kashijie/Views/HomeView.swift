import SwiftUI

/// 首页（/pages/index，2026-12-07 JS 分块核对）。
///
/// 实测结构：搜索框、收益三卡片、通知、8 个快捷入口
/// （近期收入、订单管理、代理管理、佣金明细、我的店铺、店铺分享、
/// 邀请代理、AI助理）、产品区。
/// - 收益三数来自 `POST api/admin/index/app`：
///   累积收益（预估）= year_balance、待结算收益（预估）= month_freeze_balance、
///   已结算收益 = month_balance（`pages-index` render 一字不差）。
/// - 通知来自 `POST api/admin/notice/new/list`，点开看详情。
/// - 产品区按 bundle 只有两个标签（`pages-index` homeTab）：
///   号卡推广（goods.getSale 列表）与卡券推广（kss.sale 卡片）；
///   “更多返佣”是卡券标签上的轮换角标文案，不是第三个列表，
///   所以这里只有两个标签；“更多”进推广页对应 tab。
@MainActor
struct HomeView: View {
    @EnvironmentObject var appState: AppState
    @State private var searchText = ""
    @State private var productTab = 0
    @State private var income: KsIncomeNumbers?
    @State private var notices: [KsNotice] = []
    @State private var products: [KsProduct] = []
    @State private var kssCards: [KsKssCard] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selectedNotice: KsNotice?
    @State private var selectedProduct: KsProduct?

    private let productTabs = ["号卡推广", "卡券推广"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // 搜索框：跳推广页，带关键字。
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("搜索号卡、卡券", text: $searchText)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .onSubmit {
                            // 搜索走推广页的 goods.getSale keyword 参数。
                            productTab = 0
                            Task { await loadProducts() }
                        }
                }
                .padding(10)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(10)

                // 收益三卡片。
                HStack(spacing: 12) {
                    incomeCard(title: "累积收益（预估）", value: income?.yearBalance)
                    incomeCard(title: "待结算（预估）", value: income?.monthFreezeBalance)
                    incomeCard(title: "已结算收益", value: income?.monthBalance)
                }

                // 通知
                VStack(alignment: .leading, spacing: 8) {
                    Text("通知")
                        .font(.headline)
                    if notices.isEmpty {
                        Text("暂无通知")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(notices.prefix(2)) { notice in
                            Button {
                                selectedNotice = notice
                            } label: {
                                HStack {
                                    Text(notice.title ?? "通知")
                                        .font(.subheadline)
                                        .foregroundColor(.primary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(notice.createdDate ?? "")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                }

                // 8 个快捷入口
                Text("快捷入口")
                    .font(.headline)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                    NavigationLink(destination: DashboardView()) {
                        shortcutItem(icon: "chart.line.uptrend.xyaxis", title: "近期收入")
                    }
                    NavigationLink(destination: OrdersView()) {
                        shortcutItem(icon: "list.clipboard", title: "订单管理")
                    }
                    NavigationLink(destination: AgentManageView()) {
                        shortcutItem(icon: "person.2", title: "代理管理")
                    }
                    NavigationLink(destination: IncomeView()) {
                        shortcutItem(icon: "yensign.circle", title: "佣金明细")
                    }
                    NavigationLink(destination: StoreView()) {
                        shortcutItem(icon: "storefront", title: "我的店铺")
                    }
                    NavigationLink(destination: StoreShareView()) {
                        shortcutItem(icon: "square.and.arrow.up", title: "店铺分享")
                    }
                    NavigationLink(destination: RecruitView()) {
                        shortcutItem(icon: "person.badge.plus", title: "邀请代理")
                    }
                    Link(destination: KsAPI.aiAssistantURL) {
                        shortcutItem(icon: "message", title: "AI助理")
                    }
                }

                // 产品区两标签
                Text("产品")
                    .font(.headline)
                Picker("产品", selection: $productTab) {
                    ForEach(0..<productTabs.count, id: \.self) { i in
                        Text(productTabs[i]).tag(i)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: productTab) { _ in
                    Task { await loadProducts() }
                }

                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else if let errorMessage {
                    ErrorStateView(message: errorMessage) {
                        Task { await loadAll() }
                    }
                } else if productTab == 0 {
                    if products.isEmpty {
                        Text("暂无商品")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity)
                    } else {
                        ForEach(products) { product in
                            Button {
                                selectedProduct = product
                            } label: {
                                ProductRowView(product: product)
                            }
                            .buttonStyle(.plain)
                        }
                        NavigationLink("更多", destination: PromoteView(initialTab: 0))
                            .font(.footnote)
                    }
                } else {
                    if kssCards.isEmpty {
                        Text("暂无卡券商品")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity)
                    } else {
                        ForEach(kssCards) { card in
                            KssCardView(card: card)
                        }
                        NavigationLink("更多", destination: PromoteView(initialTab: 2))
                            .font(.footnote)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("首页")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadAll() }
        .refreshable { await loadAll() }
        .sheet(item: $selectedNotice) { notice in
            NoticeDetailView(notice: notice)
        }
        .sheet(item: $selectedProduct) { product in
            NavigationStack {
                GoodsDetailView(product: product)
            }
        }
    }

    private func incomeCard(title: String, value: Double?) -> some View {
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

    private func shortcutItem(icon: String, title: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.blue)
            Text(title)
                .font(.footnote)
                .foregroundColor(.primary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    // MARK: - 接口

    private func loadAll() async {
        await loadIncome()
        await loadNotices()
        await loadProducts()
    }

    private func loadIncome() async {
        do {
            income = KsIncomeNumbers(dict: try await KsAPI.indexApp())
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadNotices() async {
        do {
            let items = try await KsAPI.noticeNewList()
            notices = items.compactMap { anyDict($0) }.map { KsNotice(raw: $0) }
        } catch {
            // 通知失败不挡首页，只是不显示。
        }
    }

    private func loadProducts() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            if productTab == 0 {
                var params: [String: Any] = ["current": 1, "size": 6, "status": 1]
                if !searchText.isEmpty { params["keyword"] = searchText }
                let data = try await KsAPI.goodsSale(params: params)
                products = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsProduct(raw: $0) }
            } else {
                let data = try await KsAPI.kssSale(params: ["current": 1, "size": 30])
                kssCards = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsKssCard(raw: $0) }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// 号卡商品行：图 + 标题 + 佣金 + 标签 + 结算规则。
@MainActor
struct ProductRowView: View {
    var product: KsProduct

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            productImage(urlString: product.mainImage, width: 72, height: 72)
            VStack(alignment: .leading, spacing: 6) {
                Text(product.shortName ?? product.name ?? "—")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                HStack(spacing: 6) {
                    Text(product.isInstantBrokerage ? "秒返佣金" : "佣金")
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.12))
                        .cornerRadius(4)
                    Text("￥" + moneyText(product.agentBrokerage))
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.red)
                    if product.hasBonus, let bonus = product.otherBrokerage {
                        Text("奖金￥" + moneyText(bonus))
                            .font(.caption)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.15))
                            .cornerRadius(4)
                    }
                }
                if let commission = product.commission {
                    Text("结算规则：" + commission)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                HStack(spacing: 8) {
                    if let tag = product.packageAttribution { tagChip(tag) }
                    if let tag = product.delivery { tagChip(tag) }
                    if let tag = product.activateType { tagChip(tag) }
                    if let tag = product.ageLimit { tagChip(tag) }
                    if let tag = product.optionNumber { tagChip(tag) }
                }
            }
        }
        .padding(.vertical, 8)
    }

    private func tagChip(_ text: String) -> some View {
        Text(text)
            .font(.caption2)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color(.secondarySystemBackground))
            .cornerRadius(4)
    }
}

/// 卡券卡片：品牌 + 标题 + 规格（period）。
@MainActor
struct KssCardView: View {
    var card: KsKssCard

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                productImage(urlString: card.goodsImage, width: 56, height: 56)
                VStack(alignment: .leading, spacing: 4) {
                    Text(card.title ?? card.brand)
                        .font(.subheadline)
                        .fontWeight(.medium)
                    if let typeText = card.typeText {
                        Text(typeText)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    if let client = card.client {
                        Text("适用范围：" + client)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            if !card.specs.isEmpty {
                ForEach(Array(card.specs.prefix(4).enumerated()), id: \.offset) { _, spec in
                    HStack {
                        Text(anyString(spec["period"]) ?? "—")
                            .font(.footnote)
                        Spacer()
                        if let img = anyString(spec["goods_img"]), !img.isEmpty {
                            Text("有图")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                if card.specs.count > 4 {
                    Text("共 \(card.specs.count) 个规格")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 8)
    }
}

/// 通知详情：标题 + 时间 + 富文本转纯文本。
@MainActor
struct NoticeDetailView: View {
    var notice: KsNotice

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(notice.title ?? "通知")
                    .font(.headline)
                if let date = notice.createdDate {
                    Text(date)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Text(stripHTML(notice.details ?? ""))
                    .font(.body)
            }
            .padding()
        }
        .navigationTitle("通知详情")
        .navigationBarTitleDisplayMode(.inline)
    }
}
