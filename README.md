# 卡世界 Kashijie

卡世界号卡推广平台代理端「卡世界系统」的非官方第三方 iOS 客户端
（SwiftUI，iOS 16.2+）。底部 4 个 tab（首页 / 推广 / 收入 / 我的），
登录走站内原页（WKWebView），其余全部原生界面。

## 版本

v1.0.0。App 内不写构建日期、构建号与 commit。

## 功能对照

- 审计报告：`GAP_AUDIT.md`（17 个页面/入口；接口地址、JS 文件名、
  响应格式、登录失效码、token 键名全部未知，待手机浏览器探查）
- 接口细节 SPEC：`SPEC_DETAILS.md`（实测确认的结构、规则与排除项）

## v1.0.0 状态

- 脚手架：登录（站内页）+ 4 个 tab + 全部二级页面结构已搭好，
  数据区诚实标注“接口待接入”，不编假数据。
- 接口一个未接通：代理系统域名云端与本机都连不上，只有用户手机
  浏览器能打开，接口探查清单见 `GAP_AUDIT.md` §5。接口确认后按
  清单逐个接入。

## 构建

GitHub Actions（`.github/workflows/build-unsigned-ipa.yml`，macos-26-intel，
XcodeGen + xcodebuild archive，未签名 IPA，供全能签等侧载安装）。

## 注意

- 登录与各功能只在真机验证后才算数；未验证的项见 GAP_AUDIT.md
  第 5 节与 SPEC_DETAILS.md。
- GitHub `ksjhk` 的卡世界开放平台（卡券/酒店/电影票 API）与号卡代理
  系统无关，不得用作本 App 接口（见 SPEC_DETAILS.md §5）。
- Release 页的 Source code zip 不是 IPA；IPA 用 `dist/kashijie.ipa`
  的 raw 与 Pages 链接下载。
