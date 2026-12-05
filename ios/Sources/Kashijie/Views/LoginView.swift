import SwiftUI
import WebKit

// MARK: - 登录页（站内页 WKWebView）
//
// 依据：GAP_AUDIT.md §3.1、§7。
// - 登录页 https://am.ksjhaoka.com/pages/agent_login，标题「卡世界系统」；
//   账号登录（账号或手机号 + 密码 + 图形验证码）或短信登录，
//   默认账号登录；页上无注册入口、无底部导航。
// - 初次加载约 15–20 秒空白/转圈：加载慢是站方本身的情况，App 不因此
//   报错，只显示“正在加载”并等它。
// - 原生登录不做：卡世界的登录接口地址未知，没法像趣好推 v1.0.0 那样
//   先试原生登录；直接走趣好推 v1.0.4 以后的做法——登录这一步用
//   WKWebView 打开站方自己的登录页，站方自己的 JS 在里面取图形验证码、
//   发短信、提交；App 只从 localStorage 读登录态，登上后其余全部功能
//   仍是原生界面，不是套壳。
//
// 校验（趣好推 v1.0.9 修闪屏的教训）：读到登录态先校验，通过才进首页；
// 登录失效就清掉旧登录态留在登录页；网络错误不清除、等下一轮。
// 卡世界 v1.0.0 的用户信息接口地址未知，所以校验暂用站内页信号
// （见 KsAPI.validateSession）：站内页离开登录页 + localStorage 里
// 有非空登录态值，两者都满足才算登录成功。接口一确认，校验改成
// 先调用户信息接口（调用点在 KsAPI.validateSession，不用改这里）。
@MainActor
struct LoginView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var webViewBox = WebViewBox()
    @State private var didSucceed = false
    @State private var webKey = UUID()
    @State private var isLoadingPage = true

    var body: some View {
        VStack(spacing: 0) {
            Text("登录使用站方原页，验证码在页内完成；登录成功后自动回到 App，其余功能均为原生界面。")
                .font(.footnote)
                .foregroundColor(.secondary)
                .padding(.horizontal)
                .padding(.vertical, 8)
            ZStack {
                KashijieSiteWebView(url: KsAPI.loginPageURL, box: webViewBox, isLoadingPage: $isLoadingPage)
                    .id(webKey)
                if isLoadingPage {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("正在加载登录页，请稍候…")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                        Text("首次加载约 15–20 秒是站方本身的速度")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemBackground))
                }
            }
            HStack {
                Button("回到登录页") { isLoadingPage = true; webKey = UUID() }
                Spacer()
                Button("刷新") { isLoadingPage = true; webKey = UUID() }
            }
            .font(.footnote)
            .padding(.horizontal)
            .padding(.vertical, 6)
        }
        .navigationTitle("登录")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            while !Task.isCancelled, !didSucceed {
                if await checkLoginFromWebView() { break }
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
    }

    /// 每 2 秒从 WebView 里取一次登录信号：
    /// 1. 当前地址是否离开了 /pages/agent_login；
    /// 2. localStorage 枚举（键名未知，全量枚举，不猜键名）。
    /// 两者都满足才算登录成功。
    private func checkLoginFromWebView() async -> Bool {
        guard !didSucceed, let webView = webViewBox.webView else { return false }
        let currentURL = webView.url?.absoluteString ?? ""
        guard !currentURL.contains("agent_login") else { return false }
        let snapshotJSON: String? = await withCheckedContinuation { continuation in
            webView.evaluateJavaScript(
                "(() => { const o={}; for (let i=0;i<localStorage.length;i++){const k=localStorage.key(i); try{o[k]=localStorage.getItem(k)||'';}catch(e){}} return JSON.stringify(o); })()"
            ) { result, _ in
                continuation.resume(returning: result as? String)
            }
        }
        guard let snapshotJSON,
              let data = snapshotJSON.data(using: .utf8),
              let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return false }
        var values: [String: String] = [:]
        for (key, value) in raw {
            if let s = anyString(value) { values[key] = s }
        }
        let snapshot = LocalStorageSnapshot(values: values)
        let ok = await KsAPI.validateSession(leftLoginPage: true, storedAuthValue: snapshot.anyNonEmptyValue)
        guard ok else { return false }
        didSucceed = true
        _ = appState.auth.applyLoginSnapshot(snapshot)
        return true
    }
}

/// 持有 WKWebView 的盒子：UIViewRepresentable 的 makeUIView 里把建好的
/// WebView 交出来，供 SwiftUI 侧的 localStorage 轮询用。
private final class WebViewBox: ObservableObject {
    var webView: WKWebView?
}

/// 站方登录页的 WKWebView（系统浏览器内核，默认手机 UA）：
/// 站方自己的登录流程（账号/短信/图形验证码、忘记密码）全程在里面跑，
/// App 不插手，只读 localStorage。
private struct KashijieSiteWebView: UIViewRepresentable {
    let url: URL
    let box: WebViewBox
    @Binding var isLoadingPage: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(isLoadingPage: $isLoadingPage)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        box.webView = webView
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        var isLoadingPage: Binding<Bool>

        init(isLoadingPage: Binding<Bool>) {
            self.isLoadingPage = isLoadingPage
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoadingPage.wrappedValue = false
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            isLoadingPage.wrappedValue = false
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            isLoadingPage.wrappedValue = false
        }
    }
}
