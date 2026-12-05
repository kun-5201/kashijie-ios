import SwiftUI

// MARK: - 二级页面
//
// 结构按 2026-12-06 用户手机浏览器登录实测，数据一律等接口接通，
// 未接通前诚实标注“接口待接入”，不编数据、不做只有标题的空页面。

/// 订单管理（/pages/order/index）：号卡 / 卡券切换、筛选、搜索。
@MainActor
struct OrdersView: View {
    @EnvironmentObject var appState: AppState
    @State private var kind = 0
    @State private var searchText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("订单类型", selection: $kind) {
                Text("号卡").tag(0)
                Text("卡券").tag(1)
            }
            .pickerStyle(.segmented)
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("搜索订单", text: $searchText)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .onSubmit {
                        appState.toast("搜索接口待接入")
                    }
            }
            .padding(10)
            .background(Color(.secondarySystemBackground))
            .cornerRadius(10)
            Button("筛选") {
                appState.toast("筛选接口待接入")
            }
            .font(.footnote)
            PendingAPIView(
                title: kind == 0 ? "号卡订单" : "卡券订单",
                note: "订单接口待接入，接入后这里显示真实的订单"
            )
            Spacer()
        }
        .padding()
        .navigationTitle("订单管理")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 近期收入（/pages/capital/dashboard）：7 天统计、折线图、订单统计。
@MainActor
struct DashboardView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("7 天统计")
                    .font(.headline)
                HStack(spacing: 12) {
                    statCard(title: "订单数", value: nil)
                    statCard(title: "收入", value: nil)
                }
                PendingAPIView(
                    title: "收入折线图与订单统计",
                    note: "统计接口待接入，接入后这里显示真实的 7 天数据与订单统计"
                )
            }
            .padding()
        }
        .navigationTitle("近期收入")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func statCard(title: String, value: Double?) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.footnote)
                .foregroundColor(.secondary)
            Text(moneyPlaceholder(value))
                .font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(10)
    }
}

/// 我的店铺（/pages/user/store）：号卡 / 卡券模板、进入装修、
/// 进入商城（xm.ksjhaoka.com 前台）。
@MainActor
struct StoreView: View {
    @EnvironmentObject var appState: AppState
    @State private var kind = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("店铺类型", selection: $kind) {
                Text("号卡").tag(0)
                Text("卡券").tag(1)
            }
            .pickerStyle(.segmented)
            PendingAPIView(
                title: kind == 0 ? "号卡店铺模板" : "卡券店铺模板",
                note: "店铺模板接口待接入，接入后这里显示真实的模板"
            )
            Button("进入装修") {
                appState.toast("装修接口待接入")
            }
            .buttonStyle(.bordered)
            Link("进入商城", destination: KsAPI.storeFrontURL)
                .buttonStyle(.borderedProminent)
            Spacer()
        }
        .padding()
        .navigationTitle("我的店铺")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 店铺分享（/pages/user/store_share）：号卡 / 卡券店铺链接、生成海报。
@MainActor
struct StoreShareView: View {
    @EnvironmentObject var appState: AppState
    @State private var kind = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("店铺类型", selection: $kind) {
                Text("号卡").tag(0)
                Text("卡券").tag(1)
            }
            .pickerStyle(.segmented)
            PendingAPIView(
                title: kind == 0 ? "号卡店铺链接" : "卡券店铺链接",
                note: "店铺链接接口待接入，接入后这里显示真实的分享链接"
            )
            Button("生成海报") {
                appState.toast("海报接口待接入")
            }
            .buttonStyle(.borderedProminent)
            Spacer()
        }
        .padding()
        .navigationTitle("店铺分享")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 邀请代理（/pages/user/recruit）：邀请链接、招募海报、推广文案。
/// 已确认的规则（2026-12-06 浏览器实测）：默认佣金差 10。
@MainActor
struct RecruitView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("默认佣金差 10")
                .font(.subheadline)
                .foregroundColor(.secondary)
            PendingAPIView(
                title: "邀请链接",
                note: "邀请接口待接入，接入后这里显示真实的邀请链接"
            )
            HStack(spacing: 12) {
                Button("招募海报") {
                    appState.toast("海报接口待接入")
                }
                .buttonStyle(.bordered)
                Button("推广文案") {
                    appState.toast("推广文案接口待接入")
                }
                .buttonStyle(.bordered)
            }
            Spacer()
        }
        .padding()
        .navigationTitle("邀请代理")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 提现（/pages/capital/withdraw/index）。
/// 已确认的规则（2026-12-06 浏览器实测）：提现扣 10% 税，
/// 绑定支付宝 / 银行卡。
@MainActor
struct WithdrawView: View {
    @EnvironmentObject var appState: AppState
    @State private var amount = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("提现扣 10% 税")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                TextField("请输入提现金额", text: $amount)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.decimalPad)
                NavigationLink("绑定支付宝 / 银行卡", destination: WithdrawAccountView())
                SubmitButton(title: "提交提现", isBusy: false) {
                    appState.toast("提现接口待接入")
                }
                Text("提现金额、到账规则以接口接通后的页面为准")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            .padding()
        }
        .navigationTitle("提现")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 提现账户：绑定支付宝 / 银行卡的账号管理。
@MainActor
struct WithdrawAccountView: View {
    var body: some View {
        ScrollView {
            PendingAPIView(
                title: "提现账户",
                note: "提现账户接口待接入，接入后这里显示已绑定的支付宝 / 银行卡"
            )
        }
        .navigationTitle("提现账户")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 代理管理：下级代理列表与管理。
@MainActor
struct AgentManageView: View {
    var body: some View {
        ScrollView {
            PendingAPIView(
                title: "代理列表",
                note: "代理管理接口待接入，接入后这里显示真实的下级代理"
            )
        }
        .navigationTitle("代理管理")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 修改密码：字段按登录页实测的站内习惯（当前密码 / 新密码 / 确认新密码），
/// 提交等接口接通。
@MainActor
struct ChangePasswordView: View {
    @EnvironmentObject var appState: AppState
    @State private var oldPassword = ""
    @State private var password = ""
    @State private var passwordAgain = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                SecureField("请输入当前密码", text: $oldPassword)
                    .textFieldStyle(.roundedBorder)
                SecureField("请输入新密码", text: $password)
                    .textFieldStyle(.roundedBorder)
                SecureField("请确认新密码", text: $passwordAgain)
                    .textFieldStyle(.roundedBorder)
                SubmitButton(title: "确认修改", isBusy: false) {
                    appState.toast("修改密码接口待接入")
                }
            }
            .padding()
        }
        .navigationTitle("修改密码")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 更换手机号：字段按站内习惯，提交等接口接通。
@MainActor
struct ChangePhoneView: View {
    @EnvironmentObject var appState: AppState
    @State private var phone = ""
    @State private var code = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TextField("请输入新手机号", text: $phone)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.numberPad)
                HStack(spacing: 12) {
                    TextField("请输入验证码", text: $code)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.numberPad)
                    Button("获取验证码") {
                        appState.toast("短信接口待接入")
                    }
                    .buttonStyle(.bordered)
                }
                SubmitButton(title: "确认更换", isBusy: false) {
                    appState.toast("更换手机号接口待接入")
                }
            }
            .padding()
        }
        .navigationTitle("更换手机号")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 关于（/pages/about）：卡世界 App 安装、小程序、社群、使用手册、
/// 注销、退出登录、隐私协议。
/// App 安装链接的指向正在由浏览器任务确认（GAP_AUDIT.md §5 第 6 条），
/// 确认前不写链接、不猜地址。
@MainActor
struct AboutView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        List {
            Section {
                HStack {
                    Text("卡世界 App 安装")
                    Spacer()
                    Text("安装链接待确认")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                HStack {
                    Text("微信小程序")
                    Spacer()
                    Text("卡世界")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                HStack {
                    Text("社群")
                    Spacer()
                    Text("待确认")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                HStack {
                    Text("使用手册")
                    Spacer()
                    Text("待确认")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            Section {
                HStack {
                    Text("隐私协议")
                    Spacer()
                    Text("待确认")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                Button("注销账号") {
                    appState.toast("注销接口待接入")
                }
                .foregroundColor(.red)
            }
            Section {
                Button("退出登录", role: .destructive) {
                    Task { await appState.logout() }
                }
            }
        }
        .navigationTitle("关于卡世界")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 商品详情（/pages/goods/details）：套餐详情弹窗、推广链接、海报、
/// AI 推广；卡券另有调价、充值账号。
/// 从产品列表点进，列表接口未接通前本页只有结构。
@MainActor
struct GoodsDetailView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PendingAPIView(
                    title: "商品详情",
                    note: "商品详情接口待接入，接入后这里显示套餐详情、推广链接与海报"
                )
                HStack(spacing: 12) {
                    Button("推广链接") {
                        appState.toast("推广链接接口待接入")
                    }
                    .buttonStyle(.bordered)
                    Button("生成海报") {
                        appState.toast("海报接口待接入")
                    }
                    .buttonStyle(.bordered)
                    Link("AI 推广", destination: KsAPI.aiAssistantURL)
                        .buttonStyle(.bordered)
                }
            }
            .padding()
        }
        .navigationTitle("商品详情")
        .navigationBarTitleDisplayMode(.inline)
    }
}
