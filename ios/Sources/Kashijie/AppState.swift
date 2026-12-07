import Foundation
import SwiftUI
import Combine

/// 全局状态：登录态、toast、导航。
@MainActor
final class AppState: ObservableObject {
    @Published var auth = AuthStore()
    @Published var toastMessage: String?
    /// 已存 token 的校验结果：nil = 还没校验完（启动时），
    /// true = 校验通过进首页，false = 无 token 或已失效，留在登录页。
    /// 网络错误时保持 nil（token 保留，等下一轮重试，不清登录态）。
    @Published var sessionValid: Bool?
    /// 校验时的网络错误文案（nil 时不显示，登录页给重试按钮）。
    @Published var sessionCheckError: String?

    private var cancellables = Set<AnyCancellable>()
    private var sessionObserver: NSObjectProtocol?

    init() {
        // 登录态变化必须让 ContentView 立刻重绘：auth 是嵌套的 ObservableObject，
        // 只把它标 @Published 不够——内部 token 变了 AppState 自己不会发通知，
        // ContentView 读到的 isLoggedIn 还是旧值，登录成功也不跳转，
        // 杀掉重进才因为 init 时从 Keychain 读到 token 而进首页（趣好推 v1.0.4 真机 bug）。
        auth.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        sessionObserver = NotificationCenter.default.addObserver(
            forName: .ksSessionExpired, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleSessionExpired()
            }
        }
        // 启动时有已存 token 就先校验（趣好推 v1.0.9 的教训）：
        // 通过才进首页，失效就清掉留在登录页，网络错误保留 token 等重试。
        if auth.isLoggedIn {
            Task { await validateStoredSession() }
        } else {
            sessionValid = false
        }
    }

    deinit {
        if let observer = sessionObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Toast

    func toast(_ message: String) {
        toastMessage = message
    }

    // MARK: - 会话校验

    /// 校验已存 token（调 `POST api/admin/info`）。
    func validateStoredSession() async {
        sessionCheckError = nil
        switch await KsAPI.validateSession() {
        case .valid:
            sessionValid = true
        case .expired:
            auth.clearStaleSession()
            sessionValid = false
        case .networkError:
            // 网络错误不清除 token，等下一轮；sessionValid 保持 nil，
            // 登录页显示重试。
            sessionCheckError = "网络请求失败，请检查网络后重试"
            sessionValid = nil
        }
    }

    /// 登录成功后调用：校验已通过，直接进首页。
    func markSessionValid() {
        sessionCheckError = nil
        sessionValid = true
    }

    // MARK: - 登录失效

    func handleSessionExpired() {
        auth.logout()
        sessionValid = false
        toast("登录失效，请重新登录")
    }

    func logout() async {
        await KsAPI.logout()
        auth.logout()
        sessionValid = false
    }
}
