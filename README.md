# 雾屿 Mist

iPhone 上的中文隐私浏览器，适用于 iOS 17.0 或更高版本。使用原生 SwiftUI、WebKit 和系统数据保护。应用内没有第三方 SDK、账号系统或遥测。

[下载最新版未签名 IPA](https://github.com/xgou85662-ui/Mist-Isle-iOS/releases/latest/download/Mist-unsigned.ipa) · [发布记录与截图](https://github.com/xgou85662-ui/Mist-Isle-iOS/releases) · [SHA-256](https://github.com/xgou85662-ui/Mist-Isle-iOS/releases/latest/download/Mist-unsigned.sha256)

每次向 main 推送后，GitHub Actions 构建并检查应用。检查及模拟器测试通过后，自动在 Releases 中创建一个新版本。旧版保留在发布记录里。

[首页截图](https://github.com/xgou85662-ui/Mist-Isle-iOS/releases/latest/download/home.png) · [隐私防护](https://github.com/xgou85662-ui/Mist-Isle-iOS/releases/latest/download/privacy.png) · [设置](https://github.com/xgou85662-ui/Mist-Isle-iOS/releases/latest/download/settings.png)

## 开始浏览

- 点起始页的搜索框，直接输入网址或关键词。默认搜索引擎为 DuckDuckGo，点搜索框上方的引擎名称可换成必应、Google 或百度。输入时不向搜索引擎请求建议。
- 点防护盾，可在当前标签页调整广告过滤与严格模式。严格模式会关闭网页 JavaScript，限制第三方图片、脚本、样式、字体等资源，部分网站可能无法使用。
- 点底部火焰并确认即可关闭全部标签页，清理临时网站数据。切到后台也会默认立即执行。需要切换应用查验证码时，可提前在「更多 → 浏览器设置」选择延时清理。
- 收藏夹可管理常用网站，前四个显示在首页。图标来自本地资源，网页缩略图不保存。选择「复制干净链接」时，应用会先处理常见跟踪参数，并设置剪贴板仅限本机、60 秒后过期。

## 数据与边界

每个标签页单独创建 [WebKit 非持久化数据存储](https://developer.apple.com/documentation/webkit/wkwebsitedatastore/nonpersistent%28%29)。关闭标签页时停止加载、释放网页并请求 WebKit 清除该存储。应用不建立浏览历史或搜索记录数据库。系统任务切换界面使用隐私遮罩。手动保存的收藏夹写入受系统文件保护、排除备份的本地目录，设置保存在本机偏好中。清理会话保留这些内容，收藏可在「收藏夹 → 管理」中删除。延时清理取决于系统何时恢复应用，在后台被挂起时会在下次回到前台检查时限。

只允许 HTTPS 网页，禁止明文网页资源、跨应用协议跳转与未经用户点击的弹窗，拒绝网页音视频采集授权。使用 [WebKit 内容规则](https://developer.apple.com/documentation/webkit/wkcontentruleliststore) 过滤域名、隐藏常见广告容器并限制第三方 Cookie。规则未能编译时暂停网页访问。域名数量是本地规则库规模。过滤可能误伤登录、视频等功能，也无法覆盖所有同域广告。初始地址、常规点击链接与手动复制的链接会移除常见跟踪参数，保留识别到的签名查询。表单、脚本和重定向可能携带其他标识符。

雾屿不提供 VPN 或匿名网络。网站、搜索服务和网络运营方仍可能通过网络信息、账号或设备特征识别用户。系统键盘、系统反欺诈检查和网站自身行为受各自策略控制。后台遮罩无法阻止用户主动截屏。

## 构建和安装

1. 在 Mac 上准备 Xcode 16.4 和 XcodeGen，在根目录运行 `xcodegen generate`，再打开 `Mist.xcodeproj`。
2. GitHub Actions 的 [Mist iOS](https://github.com/xgou85662-ui/Mist-Isle-iOS/actions/workflows/build-unsigned-ipa.yml) 使用固定的 macOS 15 和 Xcode 16.4。archive 作业运行离线检查、禁用代码签名、生成 Payload 并检查 IPA。保存安装包后，工作流会执行模拟器检查并上传界面截图。
3. 下载 `unsigned-ipa` 构件，解压外层 ZIP，保留 IPA 原文件。未签名 IPA 需要用 [Sideloadly](https://sideloadly.io/) 或 [AltStore Classic](https://faq.altstore.io/altstore-classic/your-altstore) 自签后安装，免费 Apple ID 通常需要每 7 天重新签名。

## 资源来源

- `Mist/PeterLowe.txt` 收录 [Peter Lowe's ad and tracking server list](https://pgl.yoyo.org/adservers/) 的 hosts 格式快照，2026-12-18，3,580 条。保留原始来源说明。[下载地址](https://pgl.yoyo.org/adservers/serverlist.php?hostformat=hosts&showintro=1&mimetype=plaintext)。
- `Mist/DomainRules.swift` 含补充域名和 CSS 规则，随版本更新。应用运行时不下载规则。
- 湖景为本项目生成的原创插画。应用标志的矢量源文件位于 `Scripts/Icon.svg`。
