import Foundation
import SwiftUI
import Combine

/// 全局状态：登录态、toast、导航。
@MainActor
final class AppState: ObservableObject {
    @Published var auth = AuthStore()
    @Published var toastMessage: String?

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

    // MARK: - 登录失效

    func handleSessionExpired() {
        auth.logout()
        toast("登录失效，请重新登录")
    }

    func logout() async {
        _ = try? await KsAPI.logout()
        auth.logout()
    }
}
