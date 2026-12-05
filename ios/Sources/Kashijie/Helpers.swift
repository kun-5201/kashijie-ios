import SwiftUI

// MARK: - 通用小组件

/// 顶部 toast。
@MainActor
struct ToastOverlay: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack {
            if let message = appState.toastMessage {
                Text(message)
                    .font(.subheadline)
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.85))
                    .cornerRadius(20)
                    .padding(.top, 60)
                    .onTapGesture {
                        appState.toastMessage = nil
                    }
                    .task {
                        try? await Task.sleep(nanoseconds: 3_000_000_000)
                        if appState.toastMessage == message {
                            appState.toastMessage = nil
                        }
                    }
            }
            Spacer()
        }
        .allowsHitTesting(false)
    }
}

/// 提交按钮：忙时转圈并禁用，避免重复提交。
@MainActor
struct SubmitButton: View {
    var title: String
    var isBusy: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                if isBusy {
                    ProgressView()
                        .tint(.white)
                }
                Text(title)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .buttonStyle(.borderedProminent)
        .disabled(isBusy)
    }
}

/// 错误态：友好提示 + 重试按钮。
@MainActor
struct ErrorStateView: View {
    var message: String
    var retryTitle: String = "重试"
    var onRetry: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.title2)
                .foregroundColor(.secondary)
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            Button(retryTitle, action: onRetry)
                .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity)
        .padding()
    }
}

/// 接口待接入的占位行：诚实标注，不编数据、不留空白。
/// - title：这一块本该是什么（如“产品列表”）
/// - note：缺什么证据（如“产品列表接口待接入”）
@MainActor
struct PendingAPIView: View {
    var title: String
    var note: String = "接口待接入，接入后这里显示真实数据"

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.title2)
                .foregroundColor(.secondary)
            Text(title)
                .font(.subheadline)
                .fontWeight(.medium)
            Text(note)
                .font(.footnote)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal)
    }
}

/// 金额占位：接口未接通时显示“—”，不编数字。
func moneyPlaceholder(_ value: Double?) -> String {
    guard let value else { return "—" }
    return String(format: "￥%.2f", value)
}
