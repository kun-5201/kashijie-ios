import SwiftUI

/// 推广页（/pages/seo，2026-12-07 JS 分块核对）。
///
/// ?i=0 号卡 / 1 代理 / 2 卡券。
/// - 号卡：`POST api/admin/index/goods`
///   {current:1, size:10, keyword:"", category_id:0, status:1, get_type:"",
///    label:"", goods_query_sort:0, goods_query_other:0, goods_query_active:0,
///    city_id:0}；筛选值（分块原文）：
///   运营商 category_id：0 不限 / 3 电信 / 2 联通 / 4 广电 / 1 移动；
///   排序 goods_query_sort：0 默认 / 10 最新上架 / 11 最高佣金；
///   激活方式 goods_query_active：0 不限 / 1 自助激活 / 2 上门激活；
///   标签 goods_query_other：0 推荐 / 1 长期卡 / 3 低月租 / 2 流量多 /
///   6 可选号 / 4 送通话 / 7 省内卡 / 5 秒返佣金。
///   city_id 收货城市的城市列表接口未确认，v1.0.1 不提供城市筛选。
/// - 代理：`GET api/admin/adminUser` 列表 + 新增代理（同代理管理页）。
/// - 卡券：`GET api/admin/store_kss_mobile/sale` {current:1, size:20}，
///   品牌卡片 + 规格列表。
@MainActor
struct PromoteView: View {
    @EnvironmentObject var appState: AppState
    @State var tab = 0
    @State private var goods: [KsProduct] = []
    @State private var kssCards: [KsKssCard] = []
    @State private var agents: [KsAgent] = []
    @State private var searchText = ""
    @State private var categoryId = 0
    @State private var sortValue = 0
    @State private var activeValue = 0
    @State private var otherValue = 0
    @State private var current = 1
    @State private var pages = 1
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var errorMessage: String?
    @State private var selectedProduct: KsProduct?

    private let tabs = ["号卡", "代理", "卡券"]

    init(initialTab: Int = 0) {
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("推广", selection: $tab) {
                ForEach(0..<tabs.count, id: \.self) { i in
                    Text(tabs[i]).tag(i)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .onChange(of: tab) { _ in Task { await reload() } }

            if tab == 0 {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("搜索商品", text: $searchText)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .onSubmit { Task { await reload() } }
                }
                .padding(10)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(10)
                .padding(.horizontal)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterMenu(title: "运营商", selection: $categoryId, options: [
                            (0, "不限"), (3, "电信"), (2, "联通"), (4, "广电"), (1, "移动"),
                        ])
                        filterMenu(title: "排序", selection: $sortValue, options: [
                            (0, "默认排序"), (10, "最新上架"), (11, "最高佣金"),
                        ])
                        filterMenu(title: "激活方式", selection: $activeValue, options: [
                            (0, "不限"), (1, "自助激活"), (2, "上门激活"),
                        ])
                        filterMenu(title: "标签", selection: $otherValue, options: [
                            (0, "推荐"), (1, "长期卡"), (3, "低月租"), (2, "流量多"),
                            (6, "可选号"), (4, "送通话"), (7, "省内卡"), (5, "秒返佣金"),
                        ])
                    }
                    .padding(.horizontal)
                }
            }

            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if let errorMessage {
                ErrorStateView(message: errorMessage) {
                    Task { await reload() }
                }
            } else if tab == 0 {
                if goods.isEmpty {
                    Text("暂无商品")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                } else {
                    List {
                        ForEach(goods) { product in
                            Button {
                                selectedProduct = product
                            } label: {
                                ProductRowView(product: product)
                            }
                            .buttonStyle(.plain)
                        }
                        if current < pages {
                            Button(isLoadingMore ? "加载中…" : "加载更多") {
                                Task { await loadMore() }
                            }
                            .disabled(isLoadingMore)
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .listStyle(.plain)
                }
            } else if tab == 1 {
                if agents.isEmpty {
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
            } else {
                if kssCards.isEmpty {
                    Text("暂无卡券商品")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                } else {
                    List {
                        ForEach(kssCards) { card in
                            KssCardView(card: card)
                        }
                        if current < pages {
                            Button(isLoadingMore ? "加载中…" : "加载更多") {
                                Task { await loadMore() }
                            }
                            .disabled(isLoadingMore)
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            Spacer()
        }
        .navigationTitle("推广")
        .navigationBarTitleDisplayMode(.inline)
        .task { await reload() }
        .refreshable { await reload() }
        .sheet(item: $selectedProduct) { product in
            NavigationStack {
                GoodsDetailView(product: product)
            }
        }
    }

    private func filterMenu(title: String, selection: Binding<Int>, options: [(Int, String)]) -> some View {
        Menu {
            ForEach(options, id: \.0) { option in
                Button(option.1) {
                    selection.wrappedValue = option.0
                    Task { await reload() }
                }
            }
        } label: {
            HStack(spacing: 2) {
                Text(options.first { $0.0 == selection.wrappedValue }?.1 ?? title)
                Image(systemName: "chevron.down")
                    .font(.caption2)
            }
            .font(.footnote)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color(.secondarySystemBackground))
            .cornerRadius(16)
        }
    }

    // MARK: - 接口

    private func reload() async {
        current = 1
        pages = 1
        goods = []
        kssCards = []
        agents = []
        await loadList()
    }

    private func goodsParams() -> [String: Any] {
        [
            "current": current, "size": 10, "keyword": searchText,
            "category_id": categoryId, "status": 1, "get_type": "", "label": "",
            "goods_query_sort": sortValue, "goods_query_other": otherValue,
            "goods_query_active": activeValue, "city_id": 0,
        ]
    }

    private func loadList() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            switch tab {
            case 0:
                let data = try await KsAPI.goodsSale(params: goodsParams())
                goods = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsProduct(raw: $0) }
                pages = KsPagination(dict: anyDict(data["pagination"])).pages ?? 1
            case 1:
                let data = try await KsAPI.agentList(params: [:])
                agents = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsAgent(raw: $0) }
                pages = 1
            default:
                let data = try await KsAPI.kssSale(params: ["current": current, "size": 20])
                kssCards = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsKssCard(raw: $0) }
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
            if tab == 0 {
                let data = try await KsAPI.goodsSale(params: goodsParams())
                let more = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsProduct(raw: $0) }
                goods.append(contentsOf: more)
                pages = KsPagination(dict: anyDict(data["pagination"])).pages ?? pages
            } else {
                let data = try await KsAPI.kssSale(params: ["current": current, "size": 20])
                let more = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsKssCard(raw: $0) }
                kssCards.append(contentsOf: more)
                pages = KsPagination(dict: anyDict(data["pagination"])).pages ?? pages
            }
        } catch {
            current -= 1
            appState.toast(error.localizedDescription)
        }
    }
}
