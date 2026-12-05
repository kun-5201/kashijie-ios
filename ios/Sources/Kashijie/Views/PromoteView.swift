import SwiftUI

/// 推广页（/pages/seo，2026-12-06 浏览器实测结构）。
///
/// ?i=0 号卡 / 1 代理 / 2 卡券。
/// - 号卡：运营商筛选、标签、排序、激活方式、收货城市筛选；
/// - 卡券：分类、排序、充值方式。
/// 筛选条件与列表数据都来自接口，接口未接通前筛选点按只提示、
/// 列表只显示待接入占位，不编假商品。
@MainActor
struct PromoteView: View {
    @EnvironmentObject var appState: AppState
    @State private var tab = 0

    private let tabs = ["号卡", "代理", "卡券"]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("推广", selection: $tab) {
                ForEach(0..<tabs.count, id: \.self) { i in
                    Text(tabs[i]).tag(i)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(filtersForTab(tab), id: \.self) { filter in
                        Button(filter) {
                            appState.toast("筛选接口待接入")
                        }
                        .font(.footnote)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(16)
                    }
                }
                .padding(.horizontal)
            }

            ScrollView {
                PendingAPIView(
                    title: tabs[tab] + "推广列表",
                    note: "推广列表接口待接入，接入后这里显示真实的推广内容"
                )
            }
            Spacer()
        }
        .navigationTitle("推广")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func filtersForTab(_ tab: Int) -> [String] {
        switch tab {
        case 0:
            return ["运营商", "标签", "排序", "激活方式", "收货城市"]
        case 1:
            return ["排序"]
        default:
            return ["分类", "排序", "充值方式"]
        }
    }
}
