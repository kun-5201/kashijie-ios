import SwiftUI

/// 收入页 = 佣金明细（/pages/capital/brokerage，2026-12-06 浏览器实测结构）。
///
/// 累计 / 未结算 / 可提现三数 + 提现按钮 + 筛选 + 明细列表。
/// 金额以页面实测为准：接口未接通前一律显示“—”，不编数字。
@MainActor
struct IncomeView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 12) {
                    incomeCard(title: "累计", value: nil)
                    incomeCard(title: "未结算", value: nil)
                    incomeCard(title: "可提现", value: nil)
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
                    Button("筛选") {
                        appState.toast("筛选接口待接入")
                    }
                    .font(.footnote)
                }
                PendingAPIView(
                    title: "佣金明细列表",
                    note: "佣金明细接口待接入，接入后这里显示真实的佣金记录"
                )
            }
            .padding()
        }
        .navigationTitle("收入")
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
}
