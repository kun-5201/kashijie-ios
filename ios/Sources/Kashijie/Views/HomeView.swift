import SwiftUI

/// 首页（/pages/index，2026-12-06 浏览器实测结构）。
///
/// 实测结构：搜索框、收益三卡片、通知、8 个快捷入口
/// （近期收入、订单管理、代理管理、佣金明细、我的店铺、店铺分享、
/// 邀请代理、AI助理）、产品区三标签（号卡推广 / 卡券推广 / 更多返佣）。
/// 金额与订单数以页面实测为准：接口未接通前一律显示“—”，不编数字。
@MainActor
struct HomeView: View {
    @EnvironmentObject var appState: AppState
    @State private var searchText = ""
    @State private var productTab = 0

    private let productTabs = ["号卡推广", "卡券推广", "更多返佣"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // 搜索框：接口待接入，提交时如实提示。
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("搜索号卡、卡券", text: $searchText)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .onSubmit {
                            appState.toast("搜索接口待接入")
                        }
                }
                .padding(10)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(10)

                // 收益三卡片：接口未接通，金额一律“—”。
                HStack(spacing: 12) {
                    incomeCard(title: "累积收益", value: nil)
                    incomeCard(title: "未结算", value: nil)
                    incomeCard(title: "可提现", value: nil)
                }

                // 通知
                VStack(alignment: .leading, spacing: 8) {
                    Text("通知")
                        .font(.headline)
                    Text("通知接口待接入")
                        .font(.footnote)
                        .foregroundColor(.secondary)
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

                // 产品区三标签
                Text("产品")
                    .font(.headline)
                Picker("产品", selection: $productTab) {
                    ForEach(0..<productTabs.count, id: \.self) { i in
                        Text(productTabs[i]).tag(i)
                    }
                }
                .pickerStyle(.segmented)
                PendingAPIView(
                    title: productTabs[productTab] + "列表",
                    note: "产品列表接口待接入，接入后这里显示真实的号卡与卡券"
                )
            }
            .padding()
        }
        .navigationTitle("首页")
        .navigationBarTitleDisplayMode(.inline)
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
}
