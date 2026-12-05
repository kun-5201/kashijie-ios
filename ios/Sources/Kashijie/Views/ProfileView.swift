import SwiftUI

/// 我的页（/pages/user，2026-12-06 浏览器实测结构）。
///
/// 入口：订单管理、我的店铺、代理管理、提现账户、修改密码、更换手机号、
/// 关于卡世界。昵称与店铺名以用户信息接口为准，未接通前显示“—”，
/// 不把浏览器实测的单个账号数值写进 App（见 Models.swift 说明）。
@MainActor
struct ProfileView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("—")
                            .font(.headline)
                        Text("店铺：—")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                        Text("账号信息接口待接入")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            Section {
                NavigationLink("订单管理", destination: OrdersView())
                NavigationLink("我的店铺", destination: StoreView())
                NavigationLink("代理管理", destination: AgentManageView())
                NavigationLink("提现账户", destination: WithdrawAccountView())
            }
            Section {
                NavigationLink("修改密码", destination: ChangePasswordView())
                NavigationLink("更换手机号", destination: ChangePhoneView())
                NavigationLink("关于卡世界", destination: AboutView())
            }
            Section {
                Button("退出登录", role: .destructive) {
                    Task { await appState.logout() }
                }
            }
        }
        .navigationTitle("我的")
        .navigationBarTitleDisplayMode(.inline)
    }
}
