import SwiftUI
import UIKit

// MARK: - 登录页（原生登录，真实接口）
//
// 依据：`site/API_HUNT_2026-12-07.md` §5 + `site/FIELDS_MINED_2026-12-07.md`。
// - 先调 `POST api/admin/captcha` 取 {key, img} 显示图形验证码，点图刷新；
// - 账号登录提交 {captcha, key, login_type:"account", name, password}；
// - 短信登录提交 {captcha, key, login_type:"mobile", mobile}，
//   短信码调 `POST api/admin/mobile/captcha` {mobile}；
// - 成功返回 data:{token, is_tips, is_newtong}，存 token 后调
//   `POST api/admin/info` 取用户信息，跳首页；
// - code==2 是验证码错误，刷新图形验证码。
// - 忘记密码接口参数未确认（见 FIELDS_MINED 末节），点“忘记密码”
//   打开站方登录页处理，不编参数。
@MainActor
struct LoginView: View {
    @EnvironmentObject var appState: AppState
    @State private var mode = 0 // 0 账号登录，1 短信登录
    @State private var name = ""
    @State private var password = ""
    @State private var mobile = ""
    @State private var smsCode = ""
    @State private var captchaInput = ""
    @State private var captchaKey = ""
    @State private var captchaImage: UIImage?
    @State private var isBusy = false
    @State private var isSendingSms = false
    @State private var smsCountdown = 0
    @State private var smsTimer: Timer?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("欢迎进入卡世界")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    Text("卡世界 — 号卡推广平台")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 32)

                Picker("登录方式", selection: $mode) {
                    Text("账号登录").tag(0)
                    Text("短信登录").tag(1)
                }
                .pickerStyle(.segmented)
                .onChange(of: mode) { _ in
                    captchaInput = ""
                    Task { await loadCaptcha() }
                }

                if mode == 0 {
                    TextField("请输入账号或手机号", text: $name)
                        .textFieldStyle(.roundedBorder)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .keyboardType(.default)
                    SecureField("请输入密码", text: $password)
                        .textFieldStyle(.roundedBorder)
                } else {
                    TextField("请输入手机号", text: $mobile)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.numberPad)
                    HStack(spacing: 12) {
                        TextField("请输入短信验证码", text: $smsCode)
                            .textFieldStyle(.roundedBorder)
                            .keyboardType(.numberPad)
                        Button(smsCountdown > 0 ? "\(smsCountdown)秒" : "获取验证码") {
                            Task { await sendSmsCode() }
                        }
                        .buttonStyle(.bordered)
                        .disabled(isSendingSms || smsCountdown > 0 || mobile.isEmpty)
                    }
                }

                // 图形验证码只在账号登录时显示（站方登录页逻辑）：
                // 账号模式输入框绑 form.captcha（图形验证码）+ 点图刷新；
                // 短信模式输入框同样绑 form.captcha，但装的是 6 位短信码，
                // 旁边是“获取验证码”按钮，没有图形验证码图。
                // 两种模式提交时都带 key（页面加载时调 captcha 取到的 key）。
                if mode == 0 {
                    HStack(spacing: 12) {
                        TextField("请输入验证码", text: $captchaInput)
                            .textFieldStyle(.roundedBorder)
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                        Button {
                            Task { await loadCaptcha() }
                        } label: {
                            if let captchaImage {
                                Image(uiImage: captchaImage)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 110, height: 44)
                                    .background(Color(.secondarySystemBackground))
                                    .cornerRadius(6)
                            } else {
                                Text("点此刷新")
                                    .font(.footnote)
                                    .frame(width: 110, height: 44)
                                    .background(Color(.secondarySystemBackground))
                                    .cornerRadius(6)
                            }
                        }
                    }
                }

                SubmitButton(title: "立即登录", isBusy: isBusy) {
                    Task { await submit() }
                }

                HStack {
                    Spacer()
                    Link("忘记密码", destination: KsAPI.loginPageURL)
                        .font(.footnote)
                }

                if let error = appState.sessionCheckError {
                    ErrorStateView(message: error) {
                        Task { await appState.validateStoredSession() }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("登录")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadCaptcha() }
        .onDisappear { smsTimer?.invalidate() }
    }

    // MARK: - 接口

    private func loadCaptcha() async {
        do {
            let data = try await KsAPI.captcha()
            captchaKey = anyString(data["key"]) ?? ""
            if let img = anyString(data["img"]),
               let comma = img.firstIndex(of: ","),
               let imageData = Data(base64Encoded: String(img[img.index(after: comma)...])) {
                captchaImage = UIImage(data: imageData)
            } else {
                captchaImage = nil
            }
        } catch {
            appState.toast(error.localizedDescription)
        }
    }

    private func sendSmsCode() async {
        guard !mobile.isEmpty else {
            appState.toast("请先输入手机号")
            return
        }
        isSendingSms = true
        defer { isSendingSms = false }
        do {
            try await KsAPI.mobileCaptcha(mobile: mobile)
            appState.toast("验证码已发送")
            startSmsCountdown()
        } catch {
            appState.toast(error.localizedDescription)
        }
    }

    private func startSmsCountdown() {
        smsCountdown = 60
        smsTimer?.invalidate()
        smsTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            Task { @MainActor in
                if smsCountdown > 0 {
                    smsCountdown -= 1
                } else {
                    smsTimer?.invalidate()
                }
            }
        }
    }

    private func submit() async {
        if mode == 0 {
            guard !captchaInput.isEmpty else {
                appState.toast("请输入图形验证码")
                return
            }
        }
        if mode == 0 {
            guard !name.isEmpty, !password.isEmpty else {
                appState.toast("请输入账号和密码")
                return
            }
        } else {
            guard !mobile.isEmpty, !smsCode.isEmpty else {
                appState.toast("请输入手机号和短信验证码")
                return
            }
        }
        isBusy = true
        defer { isBusy = false }
        do {
            let data: [String: Any]
            if mode == 0 {
                data = try await KsAPI.loginAccount(name: name, password: password, captcha: captchaInput, key: captchaKey)
            } else {
                // 短信登录（站方登录页 submit 逻辑一字不差）：
                // 提交 {captcha, key, login_type:"mobile", mobile}，
                // 其中 captcha 装的是 6 位短信码（输入框绑的同一个 form.captcha），
                // key 是页面加载时调 captcha 取到的图形验证码 key。
                data = try await KsAPI.loginMobile(mobile: mobile, captcha: smsCode, key: captchaKey)
            }
            guard let token = anyString(data["token"]), !token.isEmpty else {
                appState.toast("登录返回缺少 token")
                return
            }
            let info = try await KsAPI.userInfo()
            appState.auth.applyLogin(
                token: token,
                userInfo: info,
                isTips: anyString(data["is_tips"]),
                isNewtong: anyString(data["is_newtong"])
            )
            appState.markSessionValid()
        } catch {
            // code==2 是验证码错误：刷新图形验证码（站方登录页逻辑）。
            if case APIError.serverErrorCode(2, _) = error {
                captchaInput = ""
                await loadCaptcha()
            }
            appState.toast(error.localizedDescription)
        }
    }
}
