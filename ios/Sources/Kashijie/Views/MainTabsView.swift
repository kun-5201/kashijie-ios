import SwiftUI

/// 根视图：未登录显示登录页；已登录显示底部 4 个 tab。
/// Tab 结构按 2026-12-06 用户手机浏览器登录实测：首页 / 推广 / 收入 / 我的。
struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack {
            if appState.auth.isLoggedIn {
                TabView {
                    NavigationStack {
                        HomeView()
                    }
                    .tabItem {
                        Label("首页", systemImage: "house")
                    }
                    NavigationStack {
                        PromoteView()
                    }
                    .tabItem {
                        Label("推广", systemImage: "megaphone")
                    }
                    NavigationStack {
                        IncomeView()
                    }
                    .tabItem {
                        Label("收入", systemImage: "yensign.circle")
                    }
                    NavigationStack {
                        ProfileView()
                    }
                    .tabItem {
                        Label("我的", systemImage: "person")
                    }
                }
            } else {
                NavigationStack {
                    LoginView()
                }
            }
        }
        .overlay(ToastOverlay())
    }
}
