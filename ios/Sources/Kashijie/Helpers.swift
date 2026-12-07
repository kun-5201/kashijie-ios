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

/// 金额数字（不带 ￥，调用方自己拼符号）：nil 时显示“—”。
func moneyText(_ value: Double?) -> String {
    guard let value else { return "—" }
    return String(format: "%.2f", value)
}

/// 图片地址：站方字段是相对路径时拼 IMG_URL（cdn.ksjhaoka.com），
/// 已经是完整 http(s) 地址时直接用。
func imageURL(_ path: String?) -> URL? {
    guard let path, !path.isEmpty else { return nil }
    if path.hasPrefix("http://") || path.hasPrefix("https://") {
        return URL(string: path)
    }
    return URL(string: KsAPI.imageBase + path)
}

/// 商品图：AsyncImage，失败/无图时显示灰色占位。
struct ProductImageView: View {
    var urlString: String?
    var width: CGFloat
    var height: CGFloat

    var body: some View {
        if let url = imageURL(urlString) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                default:
                    Color(.secondarySystemBackground)
                }
            }
            .frame(width: width, height: height)
            .clipped()
            .cornerRadius(8)
        } else {
            Color(.secondarySystemBackground)
                .frame(width: width, height: height)
                .cornerRadius(8)
        }
    }
}

func productImage(urlString: String?, width: CGFloat, height: CGFloat) -> some View {
    ProductImageView(urlString: urlString, width: width, height: height)
}

/// 资金变动金额：站方下发的是字符串（可能带符号），缺失显示“—”，
/// 正数补一个 + 号，负数保持原样。
func walletSignedText(_ value: String?) -> String {
    guard let value, !value.isEmpty else { return "—" }
    if value.hasPrefix("-") || value.hasPrefix("+") { return value }
    return "+" + value
}

/// 富文本转纯文本：通知详情、商品详情的 HTML 内容按纯文本显示，
/// 不渲染 HTML（站方 details 字段是富文本，App 里只取文字）。
func stripHTML(_ html: String) -> String {
    var text = html
    // 先把 <br> / <p> 换成换行，再去掉其余标签。
    text = text.replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
    text = text.replacingOccurrences(of: "</p>", with: "\n", options: .regularExpression)
    text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
    for (entity, replacement) in [
        ("&nbsp;", " "), ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"),
    ] {
        text = text.replacingOccurrences(of: entity, with: replacement)
    }
    // 连续空行压成一行。
    while text.contains("\n\n\n") {
        text = text.replacingOccurrences(of: "\n\n\n", with: "\n\n")
    }
    return text.trimmingCharacters(in: .whitespacesAndNewlines)
}
