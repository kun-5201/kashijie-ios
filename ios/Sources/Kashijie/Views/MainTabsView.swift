import SwiftUI

/// 根视图：按会话校验结果分流（趣好推 v1.0.9 的教训）。
/// - sessionValid == nil：正在校验已存 token，显示等待；
///   校验因网络失败时显示错误与重试按钮（token 保留，不清登录态）。
/// - sessionValid == true：底部 4 个 tab（首页 / 推广 / 收入 / 我的）。
/// - sessionValid == false：无 token 或已失效，显示登录页。
struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack {
            switch appState.sessionValid {
            case .none:
                VStack(spacing: 16) {
                    ProgressView()
                    Text("正在验证登录…")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    if let error = appState.sessionCheckError {
                        Text(error)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                        Button("重试") {
                            Task { await appState.validateStoredSession() }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            case .some(true):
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
            case .some(false):
                NavigationStack {
                    LoginView()
                }
            }
        }
        .overlay(ToastOverlay())
    }
}
