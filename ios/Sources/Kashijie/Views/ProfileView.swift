import SwiftUI

/// 我的页（/pages/user，2026-12-06 浏览器实测结构 + 2026-12-07 JS 分块核对）。
///
/// 头像、昵称、店铺名来自 `POST api/admin/info` 的 userInfo：
/// avatar（IMG_URL 拼接）、display_name 或 name、
/// store.store_name。入口：订单管理、我的店铺、代理管理、提现账户、
/// 修改密码、更换手机号、关于卡世界。
@MainActor
struct ProfileView: View {
    @EnvironmentObject var appState: AppState
    @State private var accounts: [KsBankAccount] = []

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    if let avatar = appState.auth.userInfo.flatMap({ anyString($0["avatar"]) }) {
                        productImage(urlString: avatar, width: 56, height: 56)
                    } else {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 48))
                            .foregroundColor(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(displayName)
                            .font(.headline)
                        Text("店铺：" + storeName)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                        if let mobile = appState.auth.userInfo.flatMap({ anyString($0["mobile"]) }) {
                            Text(mobile)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            Section {
                NavigationLink("订单管理", destination: OrdersView())
                NavigationLink("我的店铺", destination: StoreView())
                NavigationLink("代理管理", destination: AgentManageView())
                NavigationLink("提现账户", destination: WithdrawAccountView(accounts: accounts))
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
        .task {
            if let data = try? await KsAPI.bankUser() {
                accounts = (anyArray(data["list"]) ?? []).compactMap { anyDict($0) }.map { KsBankAccount(raw: $0) }
            }
        }
    }

    private var displayName: String {
        let info = appState.auth.userInfo
        return info.flatMap { anyString($0["display_name"]) }
            ?? info.flatMap { anyString($0["name"]) }
            ?? "—"
    }

    private var storeName: String {
        let store = appState.auth.userInfo.flatMap { anyDict($0["store"]) }
        return store.flatMap { anyString($0["store_name"]) } ?? "—"
    }
}
