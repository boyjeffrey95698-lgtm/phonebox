# PhoneBox iOS 版（IPA）构建包

把这个仓库里 `ios/PhoneBox` 的实验性 iOS 客户端，做成一个可以装到 iPhone 上的 `.ipa`。

---

## 先说清楚一件事

PhoneBox 的 iOS 版**只能在 macOS + Xcode 环境里编译**：它是 SwiftUI 原生 App，链接 UIKit / WebKit / CryptoKit，还依赖 iOS SDK 和 `actool` 编译图标。我这边的执行环境是一台 Linux 云主机，没有 Xcode，也没有 iOS SDK（连 xtool 这类交叉编译方案也要 Apple 账号登录后拿 `Xcode.xip`），所以**没法在这台机器上直接吐出一个能装的 IPA**。

我能做到、也已经做完的是：把「一条命令出 IPA」的整条流水线补齐并打包好，其中包括上游项目缺的两块——**App 图标**和**设备版（iphoneos）打包成 IPA 的步骤**（上游 CI 只编模拟器版）。

你现在有两条路，都不需要自己写任何构建脚本：

| 路线 | 需要什么 | 产出 |
|---|---|---|
| A. GitHub Actions（推荐） | 一个 GitHub 账号（免费） | 云端 macOS 编出 `.ipa`，直接下载 |
| B. 自己的 Mac | macOS + Xcode 16+ | 本地 `.ipa`，有开发者账号还能直接签名安装 |

---

## 包里有什么

- `ios/PhoneBox/PhoneBox/Assets.xcassets/` —— 新做的 App 图标（18 个尺寸，设计照搬 `tools/make-icon.ps1`，深色底 + 屏幕 + 三根柱状条 + 橙点）
- `ios/PhoneBox/project.yml` —— 加了一行 `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`
- `.github/workflows/ios-ipa.yml` —— 在 `macos-15` 上编设备版并打包 `Payload/PhoneBox.app → PhoneBox.ipa`，产物作为 artifact 上传；另有一条带签名的分支任务
- `build-ipa.sh` —— Mac 本地一键构建（`./build-ipa.sh` 出未签名版，`DEVELOPMENT_TEAM=xxx ./build-ipa.sh --signed` 出签名版）
- `apply-to-repo.sh` —— 上游更新后，把上面这些补丁重新打到新代码上

---

## 路线 A：GitHub Actions（没有 Mac 就走这条）

1. 在 GitHub 上新建一个**空仓库**（Private 也可以；Actions 对私有仓库每月有免费额度，公开仓库完全免费）。

2. 把本目录推上去：

```bash
cd phonebox-ios-ready
git init
git add -A
git commit -m "PhoneBox iOS + IPA pipeline"
git branch -M main
git remote add origin https://github.com/<你的用户名>/<仓库名>.git
git push -u origin main
```

3. 打开仓库的 **Actions** 页，左侧选 `ios-ipa`，右侧 **Run workflow** → 分支 `main` → 运行。

4. 等 8～15 分钟（首次要装 XcodeGen、编 SwiftUI，比热缓存慢）。跑完后点进这次运行，页面底部 **Artifacts** 里下载 `phonebox-ios-ipa-unsigned`，解压得到 `PhoneBox-unsigned.ipa`。

> 如果构建在 “Package Payload into an .ipa” 这一步失败，看日志里 `test -f` 是哪一行挂的：多半是 `www/index.html` 没被拷进 bundle，说明 `android/app/src/main/assets/www` 缺失（仓库必须完整克隆，不能只拷 `ios/` 目录）。

---

## 路线 B：自己的 Mac

```bash
brew install xcodegen
cd phonebox-ios-ready
./build-ipa.sh
```

产物在 `ios/PhoneBox/dist/PhoneBox-0.1.0-unsigned.ipa`。

有付费开发者账号（或免费 Apple ID 在 Xcode 里登录过）时：

```bash
DEVELOPMENT_TEAM=你的10位TeamID ./build-ipa.sh --signed
```

这条走 `xcodebuild archive` + `exportArchive`，产出的 IPA 已用你的证书签名，可以直接装到你账号下登记过的设备。

想在 Xcode 里直接跑真机：`cd ios/PhoneBox && xcodegen generate && open PhoneBox.xcodeproj`，Signing & Capabilities 里选自己的 Team，选设备 Run 即可。

---

## 装到 iPhone

未签名的 IPA 不能直接装，必须用你自己的 Apple ID 重新签一次：

- **Sideloadly**（Windows / macOS，最省事）：装好 iTunes 或 iCloud（Windows 需要 Apple 移动设备支持），把 `.ipa` 拖进去，填 Apple ID，Start。首次要在 iPhone 上「设置 → 通用 → VPN与设备管理」里信任开发者证书。
- **AltStore / SideStore**：装到手机上，之后可以自动续签。
- **爱思助手 / ESign**：国内常用，签名逻辑一样。
- **TrollStore**：只有当你的 iOS 版本在 TrollStore 支持列表内（一般 ≤ iOS 17.0 的特定版本）才能免签名直接装。

免费 Apple ID 的限制要提前知道：**证书 7 天过期**，到期要重新签一次；一个账号最多同时装 3 个自签 App。付费开发者账号是 1 年。

---

## 装完之后怎么用

iOS 版和安卓版共用电脑端 agent 和同一套网页面板：

1. 电脑上装好 agent（`setup.ps1` / `setup.sh`），打开设置页 `http://127.0.0.1:8765`。
2. **General → Wi-Fi & Tailscale → Let the phone connect without the USB cable**，保存，需要时重启 agent。
3. 点 **Pair a phone over Wi-Fi**，出现配对二维码和 8 位校验码。
4. iPhone 上打开 PhoneBox，扫二维码（模拟器可用「Paste a pairing link」），核对校验码一致后点 Pair。
5. 首次会弹「本地网络」权限，必须允许，否则连不上局域网地址。

用 USB 的话：先在上面配对过一次（复用证书和 token），iPhone 插上并点「信任」，agent 会通过 usbmuxd 主动连进来，面板右上角 `⋯` 里能看到 **USB cable: Connected**。

---

## 要知道的限制

- 这是上游标注 **experimental** 的客户端，只实现了「原生外壳 + 同一套网页面板」：配对、证书固定、本地网络、USB 反向连接在，安卓版的唤醒屏幕、音量键翻页、adb 自动更新这些没有。
- 面板 HTML/JS 完全来自 `android/app/src/main/assets/www`，构建时由 post-build 脚本拷进 `PhoneBox.app/www`，所以界面、组件、翻译和安卓版一致（143 个组件、30 套模板）。
- 最低 iOS 15；iPhone 8 及更早的机型（停在 iOS 16）也能装。
- 我没有在真机/Xcode 上验证过这份构建产物——这台 Linux 机器编不了 iOS。脚本和 workflow 是照上游 `.github/workflows/ios.yml` 的已验证步骤改写的，只把 `iphonesimulator` 换成 `iphoneos` 并加了 `zip` 打包，风险点集中在签名/打包这两步，日志里都能直接看到原因。

---

## 目录速查

```
phonebox-ios-ready/
├── build-ipa.sh                      # Mac 本地构建
├── iOS-IPA说明.md                    # 本文件
├── .github/workflows/ios-ipa.yml     # 云端构建（无需 Mac）
└── ios/PhoneBox/
    ├── project.yml                   # 已加 AppIcon 配置
    └── PhoneBox/Assets.xcassets/     # 新做的图标
```
