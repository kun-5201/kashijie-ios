# 卡世界 kashijie-ios 功能缺口审计

- 审计对象：卡世界号卡推广平台代理端 H5 系统「卡世界系统」
  （登录页 `https://am.ksjhaoka.com/pages/agent_login`）
- 审计方法：用户手机浏览器登录实测（2026-12-06 凌晨，登录成功，看到登录页
  与登录后各页结构）+ 官网 `www.ksjhaoka.com.cn` 公开内容 + 公开渠道探查
  （GitHub、搜索引擎、archive.org、urlscan.io、DNS、直连）。
- 审计日期：2026-12-06
- 报告不含任何密钥、token、密码、账号。

## 0. 结论速览

- 平台是**卡世界号卡分销平台**：大流量号卡一手资源，实行代理分销制，
  代理不用囤卡，电信运营商直接发卡，后台实时查询开卡进度，佣金快速到账。
  官网 `www.ksjhaoka.com.cn`（MetInfo 8.1，辽ICP备2024030131号）。
- 代理系统是 uni-app 风格 H5（路由 `/pages/...`），登录页标题「卡世界系统」。
  四个域名是同一套系统：`am.ksjhaoka.com`、`amm.ksjhaoka.com`、
  `ksjhk.com`、`mm.ksjhaoka.com`（`ksjhk.com/pages/agent_login` 打开后
  跳到 `mm.ksjhaoka.com`）。官网的代理注册与号卡办理入口指向
  `ym.kashijiehaoka.cn`（带邀请码 `s=gs0MRQQd66146`）。
- **2026-12-07 v1.0.1 更新——响应字段已从 bundle 挖出并接入**：
  从主 bundle 与 55 个动态分块的 Vue 模板/渲染函数静态挖出响应字段名，
  详见 `site/FIELDS_MINED_2026-12-07.md`（每个字段都记了来源分块 + 代码片段）。
  首页、产品列表、订单、佣金明细、近期收入、提现、推广、代理、店铺、
  分享、招募、商品详情已全部接真实接口（v1.0.1）；仍未知项见 §5（已缩减）。
  注意：字段是静态分析所得，未经登录后实测逐项验证，字段缺失时 App
  显示“—”或留空，不编数据。
- 登录后页面结构已摸清（§3，17 个页面/入口），~~但**接口地址、JS 文件名、
  响应格式、登录失效码、token 的 localStorage 键名全部未知**（§5）~~接口地址、
  JS 文件名、响应格式、登录失效码、token 键名已全部确认（§5 已更新）。
- **排除项**：GitHub 组织 `ksjhk` 的卡世界开放平台
  （`www.kashijie.com/open-api`，卡券/酒店/电影票，app_key + timestamp + MD5
  签名，接口 `/v1/goods`、`/v1/order/create` 等）与号卡代理系统无关——
  其 `docs/api.md` 全文 grep `ksjhaoka|号卡|agent|agent_login` 零命中，
  仓库自述“只与卡世界公开 API 通信，不依赖任何内部系统”。
  **不得拿这套 API 做号卡 App 的登录、订单、佣金接口**。
  `ksjhk.com` 的 archive.org 旧快照只是 FastAdmin 营销站，无代理系统。
- 登录方式两种：账号登录（账号或手机号 + 密码 + 图形验证码）或短信登录；
  登录页初次加载约 15–20 秒空白/转圈；页上无注册入口、无底部导航。
- 已确认的规则（浏览器实测）：提现扣 10% 税，绑定支付宝/银行卡；
  邀请代理默认佣金差 10。AI 助理外链 `ym2.ksjhaoka.com/kf7x2q.html`，
  客服名娜娜。店铺前台：号卡 `xm.ksjhaoka.com`、卡券 `vip.ksjhaoka.com`。
- 关于页「卡世界 App 安装」的链接指向正在由浏览器任务确认，未确认前
  不写、不猜。

## 1. 通信约定（2026-12-07 已确认，见 API_HUNT_2026-12-07.md）

- Base URL：`https://am.ksjhaoka.com`（与登录页同源），接口路径 `api/...`。
  域名按 hostname 选配置，见报告 §1。
- 请求：HTTPS + `Content-Type: application/json`，超时 60s；每次请求加
  `timestamp`（Unix 秒）；除 `api/admin/bank/check` 外，参数经 RSA 公钥
  （4096 bit，JSEncrypt，PKCS#1 v1.5）加密成 `sign` 发送；GET 放 query，
  POST 放 JSON body。
- 鉴权：`Authorization: Bearer <token>`；token 存 `token` 键（uni storage）。
- 响应包络：`{"code":0,"message":"...","data":{...}}`；`code==0` 成功；
  **登录失效码 `10` 与 `12`**（10 已实测：`{"code":10,"message":"登录失效，
  请重新登录"}`；12 仅见于 JS 拦截器）；`code==2` 验证码错。
- 登录校验：调 `POST api/admin/info`（无参数），`code==0` 即登录有效。
  登录态键名已确认，不再用站内页信号占位。

## 2. 接口总表

完整表（143 条，方法 + 是否需登录 + 参数名）见
`site/API_HUNT_2026-12-07.md` §6–§7。重点接口速览：

| 接口 | 方法 | 参数 | 用途 |
|---|---|---|---|
| `api/admin/captcha` | POST | — | 图形验证码 → `data:{key, img}` |
| `api/admin/login` | POST | `{captcha, key, login_type, name/password \| mobile}` | 登录 → `data.token` |
| `api/admin/info` | POST | — | 用户信息（登录校验用） |
| `api/admin/index/app` | POST | `{}` | 首页数据 |
| `api/admin/index/goods` | POST | `{current, size, status, ...}` | 产品列表（号卡） |
| `api/admin/app/data` | POST | — | 佣金三数 |
| `api/admin/brokerage/index` | GET | `{size, current, status, period, keyword}` | 佣金明细 |
| `api/admin/index` | POST | `{kind:"haoka"}` | 近期收入统计 |
| `api/admin/index/dashboard` | POST | `{kind}` / `{select_time, kind}` | 近期收入列表 |
| `api/admin/order` | GET | `{current, size, keyword, status, source, is_activate, goods_id, is_mobile}` | 订单列表 |
| `api/admin/show/order` | POST | `{id}` | 订单详情 |
| `api/admin/withdraw/add` | POST | `{amount, bank_id}` | 提现 |
| `api/admin/withdraw/user` | GET | `{size, current, status}` | 提现记录 |
| `api/admin/withdraw/index` | GET | `{size, current, status}` | 代理提现审核列表 |
| `api/admin/bank/user` | POST | `[]` | 提现账户 + 余额 |
| `api/admin/store/show` | POST | `{}` | 我的店铺 |
| `api/admin/adminUser` | GET/POST | `{current, size, keyword}` / `{nick_name, brokerage:10, status:1}` | 代理列表 / 新增代理 |
| `api/admin/getGoods/details` | POST | `{id}` | 商品详情 |
| `api/admin/notice/new/list` | POST | — | 通知 |
| `api/admin/store_kss_mobile/income_calendar` | GET | `{mode:"day"\|"month"}` | 收益日历 |

## 3. 逐页功能清单（17 个页面/入口，登录实测）

### 3.1 登录 `/pages/agent_login`
- 蓝底竖屏，顶部大字「欢迎进入卡世界」，其下白色圆角卡片：卡世界 Logo +
  副标题「卡世界 — 号卡推广平台」。
- 两种登录可切换，默认账号登录：
  - 账号登录：账号或手机号 + 密码 + 图形验证码（4 个带干扰线的字符，
    每次加载内容不同）+「忘记密码」+「立即登录」。
  - 短信登录：手机号 + 短信验证码 +「获取验证码」+「立即登录」；
    无密码框、无图形验证码框、无「忘记密码」链接。
- 「忘记密码」：手机号、验证码（含「获取验证码」）、设置密码、
  再次输入密码、「取消/确定」（弹窗结构见过，未见渲染，未填写未提交）。
- 页上无注册入口、无底部导航、无其他功能菜单。
- 初次加载约 15–20 秒空白/转圈，是站方本身的速度。

### 3.2 首页 `/pages/index`
- 搜索框、收益三卡片、通知、8 个快捷入口、产品区三标签。
- 8 个快捷入口：近期收入、订单管理、代理管理、佣金明细、我的店铺、
  店铺分享、邀请代理、AI助理。
- 产品区三标签：号卡推广 / 卡券推广 / 更多返佣。
- 收益三卡片的字段名、通知内容、产品列表字段均未知（§5）。

### 3.3 推广 `/pages/seo`
- `?i=0` 号卡 / `?i=1` 代理 / `?i=2` 卡券。
- 号卡：运营商筛选、标签、排序、激活方式、收货城市筛选。
- 卡券：分类、排序、充值方式。
- 列表字段、筛选参数均未知（§5）。

### 3.4 收入 = 佣金明细 `/pages/capital/brokerage`
- 累计 / 未结算 / 可提现三数、提现按钮、筛选、明细列表。
- 金额字段与列表字段未知（§5）。

### 3.5 我的 `/pages/user`
- 入口：订单管理、我的店铺、代理管理、提现账户、修改密码、
  更换手机号、关于卡世界。
- 账号昵称、店铺名、头像字段未知（§5）。浏览器实测的单个账号数值
  见 SPEC_DETAILS.md §0，不进 App。

### 3.6 订单管理 `/pages/order/index`
- 号卡 / 卡券切换、筛选、搜索。
- 订单字段、状态字典均未知（§5）。

### 3.7 近期收入 `/pages/capital/dashboard`
- 7 天统计、折线图、订单统计。
- 统计字段未知（§5）。

### 3.8 我的店铺 `/pages/user/store`
- 号卡 / 卡券模板、进入装修、进入商城（到 `xm.ksjhaoka.com` 前台）。
- 模板字段、装修方式未知（§5）。

### 3.9 店铺分享 `/pages/user/store_share`
- 号卡 / 卡券店铺链接、生成海报。
- 链接格式、海报生成方式未知（§5）。

### 3.10 邀请代理 `/pages/user/recruit`
- 邀请链接、招募海报、推广文案。
- 已确认规则：默认佣金差 10。
- 邀请链接格式、佣金差可调范围未知（§5）。

### 3.11 AI 助理（外链）
- `ym2.ksjhaoka.com/kf7x2q.html`，客服名娜娜。
- 打开后是否跳转到别的域名未知（§5 第 8 条）。

### 3.12 提现 `/pages/capital/withdraw/index`
- 已确认规则：提现扣 10% 税，绑定支付宝/银行卡。
- 提现金额上下限、到账时间、提现接口未知（§5）。

### 3.13 商品详情 `/pages/goods/details`
- 套餐详情弹窗、推广链接、海报、AI 推广；卡券另有调价、充值账号。
- 商品字段、调价规则未知（§5）。

### 3.14 提现账户（我的 → 提现账户）
- 支付宝/银行卡账号管理。
- 字段与接口未知（§5）。

### 3.15 修改密码 / 更换手机号（我的 → 对应入口）
- 字段按站内习惯（修改密码：当前密码/新密码/确认新密码；
  更换手机号：新手机号/验证码），提交接口未知（§5）。

### 3.16 关于 `/pages/about`
- 卡世界 App 安装、小程序、社群、使用手册、注销、退出登录、隐私协议。
- App 安装链接指向待确认（§5 第 6 条）；其余各项内容未知。

## 4. 关键规则数字汇总（只写实测确认的）

| 规则 | 数值 / 说明 |
|---|---|
| 提现税 | 扣 10% 税 |
| 提现绑定 | 支付宝 / 银行卡 |
| 邀请代理默认佣金差 | 10 |
| 登录页初次加载 | 约 15–20 秒空白/转圈 |
| 图形验证码 | 4 个带干扰线的字符，每次加载内容不同 |
| 底部导航 | 4 个：首页 / 推广 / 收入 / 我的 |
| 快捷入口 | 8 个（见 3.2） |

## 5. 未确认项（2026-12-07 v1.0.1 更新）

响应字段名已从 bundle 静态挖出并接入（`site/FIELDS_MINED_2026-12-07.md`）。
以下仍未知，需登录后实测逐项验证，不编数：

1. **静态挖出的字段未经登录后实测验证**：`index/app` 除三数外的字段、
   `index/goods` 商品项除已列外的字段、`brokerage/index` pagination 除 pages
   外的字段、订单列表项金额类字段、`order/show` 金额/佣金/支付方式、
   `getGoods/details` 除 id/poster 外的字段、`kss.orderList` data.counts 内部字段、
   dashboard 图表 series 内字段（按 qiun 图表库常规形状理解，未逐字段确认）、
   `user.info`、`bank/user` 除已列外的字段。
2. **`kind` 的全部取值**：默认 `"haoka"`；卡券/其他 tab 的取值未在 JS 里直接出现。
3. **`kss/goods/index` code 18 的触发条件**（缺哪个参数）。
4. **`code 12` 的服务端文案**（仅 JS 拦截器提到，未实测）；`code 2` 之外的登录错误码。
5. **部分接口参数名**：`getUserTree`、`profileSummary`、`editPassWord`
   （修改密码）、`editMobile`（更换手机号）、`getRegion`、`getHotList`、
   `supplyData`、`kss.orderPlace` 等（URL 与方法已知，页面分块里未出现调用处）。
   因此 v1.0.1 里修改密码、更换手机号、注销账号暂不提供提交流程，
   页面上诚实标注“接口参数未确认，请在站内页办理”。
6. **关于页 App 安装链接**：`/pages/about` 里「卡世界 App 安装」的指向（待确认）。
7. **AI 助理外链**：`ym2.ksjhaoka.com/kf7x2q.html` 打开后的最终 URL。
8. **其余未确认**：提现上下限与到账时间（接口已知，规则待实测）；商品字段与
   卡券调价规则；隐私协议与使用手册内容；社群入口。
9. **v1.0.1 明确不做的流程**：绑定新提现账户（要身份证正反面照片 + 预留手机号 +
   图形验证码 + 人脸核验）；店铺装修（模板字段未确认）；收货城市筛选
   （城市列表接口参数未确认）。以上页面只展示已确认的部分，不编流程。

## 6. 原生 App 复刻最难的 3 个点（2026-12-07 更新）

1. **响应字段名仍未知**：接口地址、方法、参数已全部确认，但各接口返回的
   `data` 字段名须登录后调一次才知道；App 接入时先按接口表接方法，
   字段映射等登录后实测再定，不能批量编。
2. **登录态已解决**：token 键名 `token`、鉴权头 `Authorization: Bearer`、
   登录失效码 `10`/`12`、校验接口 `api/admin/info` 全部确认；
   登录校验改成用户信息接口校验（调用点已留好，见 SPEC §1）。
3. **网络已打通**：上海腾讯云服务器 SOCKS5 隧道可用（`127.0.0.1:1080`），
   云端可经隧道复现请求；App 侧验证仍须用户真机联网实测，云端 CI 只验编译与打包。
