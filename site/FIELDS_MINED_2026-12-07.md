# 卡世界 v1.0.1 响应字段挖掘记录（2026-12-07，JS 分块静态分析）

方法：grep/Python 读 `site/probe/chunks/` 各页分块的 `$http` 调用点、`.then` 赋值与 render 函数字段访问。
未登录、未调接口。挖不到的写“未知”，不猜。

## 已确认的字段

### 首页
- `data.indexApp` POST `api/admin/index/app` → data：`year_balance`（累积收益（预估））、`month_freeze_balance`（待结算收益（预估））、`month_balance`（已结算收益）。来源：`pages-index.63e25c92.js` render `t.data.year_balance` 等；`pages-capital-dashboard.f8c3028f.js` 同样三字段。
- `goods.getSale` POST `api/admin/index/goods` → data：`{list[], pagination{total,current,size,pages}}`。list 项：`main_img`（图，IMG_URL+）、`short_name`（标题）、`brokerage_type`（2/4/5=秒返佣金）、`agent_brokerage`（佣金 ¥）、`p_status`（1→奖金 tag）、`other_brokerage`（奖金）、`package_attribution`、`delivery`、`option_number`、`age_limit`、`activate_type`、`commission`（结算规则）、`initial_charge_channel`（首充渠道）、`forbidden_area`（不发货地）。详情弹窗（goodsData=列表项本身）：`goods_id`、`name`、`img`、`detail`（富文本）。来源：`pages-seo.42a5c222.js` `_l(e.goods.list…)` render；`pages-index.63e25c92.js` goodsData。请求参数首页默认 `{current:1,size:6,status:1}`；推广页 `{current:1,size:10,keyword:"",category_id:0,status:1,get_type:"",label:"",goods_query_sort:0,goods_query_other:0,goods_query_active:0,city_id:0}`。
- `user.notice` POST `api/admin/notice/new/list` → data 数组，项：`id`、`title`、`created_date`、`details`（富文本）、`countdown`。来源：`pages-index.63e25c92.js` notice 弹窗 render；`user.noticeLook` `{id}`。

### 佣金明细
- `data.brokerage` POST `api/admin/app/data` → data：`add_up_balance`（累积收益）、`freeze_balance`（推卡返佣（未结算））、`agent_freeze_balance`（代理返佣（未结算））、`account`（可提现（已结算））。来源：`pages-capital-brokerage.acb0b56e.js` render。
- `capital.brokerage` GET `api/admin/brokerage/index` → data：`{list[], pagination}`。list 项：`store_admin_name`、`id`、`is_kss`、`admin_name`、`type`（卡券时 3=活动奖励）、`order_no`、`status_text`（结算状态）、`remark`、`brokerage_text`（佣金金额）、`other_brokerage`（>0 显示 (+x)）、`activate_time`（右下时间）。排序键 `activate_time||created_time||update_time`。参数 `{size:20,current:1,type,status,period,keyword}`，status：null 全部 / 1 已结算 / 0 未结算 / 2。来源：同上。
- `capital.kssBrokerage` GET `api/admin/brokerage/kss` → data 为数组，直接并进 list。来源：同上。

### 近期收入
- `data.index` POST `api/admin/index` `{kind}`（默认 `"haoka"`）→ data：`year_balance`、`month_freeze_balance`、`month_balance`、`list_h5{}`、`listh5_7{}`、`listh5_183{}`、`income_meta{has_history,max_amount,max_date}`。来源：`pages-capital-dashboard.f8c3028f.js` getIndex + data() 初始态。
- `data.order` POST `api/admin/index/dashboard` `{kind}` 或 `{select_time,kind}` → data = list：`{order_h5:{categories,series}}`（qiun 图表对象）。来源：同上 getList + data() 初始态 `list:{order_h5:{}}`。
- `data.dashboard30` POST `api/admin/my/dashboard30` → data.`listh5_183`。来源：同上 goodsChange。时间档：1=7天 / 2=30天 / 3=半年。

### 订单
- `order.getOrderList` GET `api/admin/order` → data：`{list[], pagination}`，只读了 `pagination.pages`（`pages > current` 才翻页）。参数 `{current:1,size:10,keyword:"",status:"",source:"",is_activate:"",goods_id:"",is_mobile:true}`。筛选值：status 1 待发货 / 7 待审核 / 2 已发货 / 9 开卡失败；source 1 代理订单 / 2 我的订单；is_activate 0 未激活 / 1 已激活；商品分类 3 电信 / 2 联通 / 1 移动 / 4 广电。list 项：`id`、`goods_text`（商品名）、`order_no`、`consignee`（收件人）、`status`（数字）、`statuss`（字符串，双 s）、`is_activate`、`is_activates`、`store_id`、`reason`（失败原因/审核状态）、`shipping_time`（秒时间戳）；详情弹窗另有 `goods_ids`、`created_time`、`option_phone`（生产号码）、`update_time`、`phone`、`waybill_no`、`waybill_firm`、`id_card_no`、`provinces`/`citys`/`districts`/`address`、`img`（IMG_URL+）、`detail`（富文本）。来源：`pages-order-index.6d122d26.js`。
- `order.getOrderTotal` GET `api/admin/order/total`（与列表共用 param）→ data：`order_total`（全部）、`activate_total`（激活）、`my_order_total`（我的）、`other_order_tatal`（代理，注意拼写就是 tatal）、`no_activate_total`（未激活）、`lose_order_total`（开卡失败）、`wait_order_total`（待审核）、`shipment_order_total`（待发货）、`shipped_order_total`（已发货）。来源：同上。
- `order.orderShow` POST `api/admin/show/order` `{id}` → show：`goods_img`（IMG_URL+）、`goods_ids`、`label`（订单备注）、`statuss`、`is_activates`、`admin_name`（推广人）、`consignee`、`phone`、`id_card_no`（身份信息）、`provinces`/`citys`/`districts`/`address`、`order_no`、`waybill_firm`、`waybill_no`、`option_phone`（新卡号码）、`fail_reason`（最新动态原文）、`update_time`、`id`。`order.orderLabel` `{id,label}` 改备注。来源：`pages-order-show.fe681af8.js`。
- `order.getOrderExpress` POST `api/index/order/express` `{order_no}` → data 数组，项 `{desc,time}`。来源：`pages-order-index.6d122d26.js`。
- `order.getAllGoodsPage` POST `api/admin/getAllGoods` `{category_id}` → data 直接是数组，项 `{id,name}`。来源：同上。
- 卡券订单 `kss.orderList` GET `api/admin/store_kss_mobile/order/list` → data `{list,counts,stats{amount,commission,count},pagination}`。参数 `{current:1,size:10,keyword?,status?,goods_type?,start_date?,end_date?}`；状态 3 已到账 / 1 充值中 / 5 已退款；类型 2 官方直充 / 1 卡密兑换。list 项：`id`、`ordersn`、`status`、`status_text`、`goods_name`、`recharge_info`、`pay_time_text`、`finish_time_text`、`price`、`commission`、`goods_id`。`kss.orderShow` `{id}` → vch：`ordersn`、`status_text`、`goods_name`、`recharge_info`、`type_text`、`price`、`password`（卡密或 URL）、`created_text`、`finish_time_text`、`used_text`、`detail_query`、`status`、`goods_id`、`id`。来源：`pages-order-index.6d122d26.js` 内 kss 模块。

### 商品
- `goods.details` POST `api/admin/getGoods/details` `{id}` → goods：本页 render 只读 `id`、`poster[]`（轮播）。推广链接 `seo_url = HOME_URL + "/show/?s=" + userInfo.store_id + "&id=" + goods.id`；复制到抖音时把 `kashijiehaoka.cn` 换成 `ksjhk.com`。`goods.poster` `{id}` 生成海报后重取；`goods.getLibrary` `{type:3}` → data 直接是 AI 文案字符串。来源：`pages-goods-details.c4a2b06b.js`。

### 提现
- `capital.bank` POST `api/admin/bank/user`（参数 `[]`）→ bank：`balance`（可提现金额）、`freeze_balance`（待结算金额）、`total_balance`（累计金额）、`list[]`、`alpay_now_month_coupon_num`、`bank_now_month_coupon_num`、`wechat_now_month_coupon_num`、`alpay_next_month_coupon_num`、`bank_next_month_coupon_num`。bank.list 项：`id`、`type`（1 支付宝 / 2 银行卡 / 3 微信）、`bank_text`、`coupon_num`。来源：`pages-capital-withdraw-index.6e82389b.js`。
- `capital.withdrawAdd` POST `api/admin/withdraw/add` `{amount,bank_id}`；金额正整数 ≥1 元 ≤余额；税 10%（页面显示 `扣税：othernewbalance 预计到账 newbalance`）。来源：同上。
- `capital.withdrawLog` GET `api/admin/withdraw/user` → data `{list[],pagination}`。项：`update_time`、`type_text`（提现方式）、`real_name`、`bank_name`、`card_no`、`reason`（备注）、`created_time`、`amount`（提现金额）、`account`（到账金额）、`status`（0 待审核 / 1 已打款 / 2 拒绝）、`status_text`。来源：`pages-capital-withdraw-list.c0d45ae7.js`。
- `capital.walletLog` GET `api/admin/wallet/log` → dataLog `{list[],pagination}`。项：`create_time`（变动时间）、`category_text`（变动方式）、`wallet`（变动资金）、`before`（变动前）、`after`（变动后）。来源：同上。
- `capital.withdrawAgent` GET `api/admin/withdraw/index`（提现页下方列表）→ data.list 项：`created_time`、`id`（提现编号）、`amount`（申请金额）、`tax_price`（缴纳税款）、`status_text`（打款状态）、`status`。来源：`pages-capital-withdraw-index.6e82389b.js`。

### 我的 / 店铺 / 代理
- `user.info` POST `api/admin/info` → userInfo：`id`、`mobile`、`avatar`、`name`、`display_name`、`store`（对象）、`store_id`、`poster[]`、`store_poster[]`、`is_partner`、`isAdministrators`、`open_status`、`new_user`、`new_order`、`is_yindao`、`brokerage_title`、`wx_notice_status`、`is_coupon`、`is_order`。来源：全分块 `userInfo.*` 访问统计。
- `user.myStore` POST `api/admin/store/show` → store：`store_id`、`store_name`、`store_logo`、`brokerage`（默认佣金差）、`auto_added`、`is_service`、`is_read`、`id`。来源：`pages-user-store.a0a2c76e.js` 等多分块 `store.*` 访问。
- 店铺分享链接 = HOME_URL + `"/?s="` + store.store_id（`pages-user-store_share.15d04c4c.js` agentUrl `"/?s="`）；邀请代理链接 = HOME_URL + `"/invite?s="` + store.store_id（`pages-user-agent.de2f588b.js` agentUrl `"/invite?s="`）。
- `user.getAgentList` GET `api/admin/adminUser` `{current:1,size:10,keyword:""}` → data `{list[],pagination}`。项：`created_time`、`avatar`（IMG_URL+"/"+avatar）、`name`（登录账号）、`store_name`、`nick_name`（真名）、`mobile`、`distribution_name`（代理上级）、`brokerage_diff`（佣金差，仅当 userInfo.id==distribution_id 显示）、`id`、`distribution_id`。来源：`pages-user-agent.de2f588b.js`。
- `user.getAgentData` POST `api/admin/index/agent/data`（参数 `[]`）→ agentData：`total_agent_number`（总代理数）、`total_agent_order_number`（有效代理数）、`month_freeze_balance`（代理返现待结算）、`month_balance`（代理返现已到账）。来源：同上。
- `user.getUserBank` POST `api/admin/bank/user/show` `{admin_id}` → agentBank `{balance,list[]}`；list 项：`type_text`、`real_name`、`bank_name`（type==2 时）、`card_no`（type==1 称“账号”否则“卡号”）、`type`。来源：同上。
- `user.addAgent` POST `api/admin/adminUser` `{nick_name,brokerage:10,status:1}`；`user.updateAgent` 同上 + `id`；`user.delAgent` `{id}`；`user.storeField` `{field,value}`（field=`brokerage` 时 0–40 整数）。来源：同上。

### 登录
- `user.captcha` POST `api/admin/captcha`（参数 `[]`）→ data `{key,img,sensitive}`；`form.key=t.data.key`，`captchaImg=t.data.img`。来源：`pages-agent_login.73077aaf.js`。
- `user.login` POST `api/admin/login` → 成功：`a=o.data`，存 `token=a.token`，调 `getUserInfo()`，`localStorage.is_tips=a.is_tips`，`localStorage.is_newtong=a.is_newtong`，跳 `/pages/index`（wechat_n==1 时跳 `/pages/order/index`）；`code==2` 时刷新图形验证码。来源：同上。
- `user.autoLogin` POST `api/admin/auto/login` `{token}`。来源：同上。

### 通知
- `user.noticeList` GET `api/admin/notice/list` → data `{list[],pagination}`。项：`title`、`created_date`、`details`（富文本）。来源：`pages-user-notice.d5c9b1cd.js`。

### 卡券在售
- `kss.sale` GET `api/admin/store_kss_mobile/sale` → data `{list[],pagination,active_count,off_count,vip}`。list 项按 `brand` 分组 → `groups[{top_name,specs[{goods_id,goods_img,period}]}]`；卡片：`brand`、`title`、`type_text`、`client`、`category_name`、`goods_img`。来源：`pages-seo.42a5c222.js` kss 模块。
- `kss.incomeCal` GET `api/admin/store_kss_mobile/income_calendar` `{mode:"day"|"month"}` → data `{days|months,total}`；days/months 为日期→金额的对象。来源：`pages-index.63e25c92.js` loadCal。

## 仍未知（登录后实测才能确认，不编）
1. `indexApp` 除三数外的其他字段；`goods.getSale` 列表项除已列外的字段（如下单链接、库存）。
2. `brokerage/index` 的 `pagination` 除 `pages` 外的字段（total/current/size 是否返回）。
3. 订单列表项的金额类字段（单价/实付/佣金/支付时间）；`orderShow` 的金额/佣金/支付方式字段。
4. `goods.details` 除 `id`、`poster` 外的全部字段。
5. `kss.orderList` 的 `data.counts` 内部字段。
6. 近期收入图表 `order_h5` / `list_h5` / `listh5_7` / `listh5_183` 的 series 内字段（按 qiun 图表库常规形状 `{categories,series:[{name,data}]}` 理解，未逐字段确认）。
7. `user.info` 除已列字段外的字段；`bank/user` 除已列字段外的字段。
8. `kind` 除 `"haoka"` 外的取值；`code 12` 的服务端文案（未实测）。
9. `getUserTree`、`profileSummary`、`editPassWord`、`editMobile`、`getRegion`、`getHotList`、`supplyData`、`kss.orderPlace` 等接口的参数名（分块里无调用处）。
