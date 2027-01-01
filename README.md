# vmao2 · 猫咪输入法（iOS 版）

`cat-keyboard` 的 iOS 原生移植版本：Swift + UIKit 手工绘制键盘，4 只猫咪（小黑猫 / 大橘猫 / 三花猫 / 暹罗猫）、双爪 38ms 直拍 + 120ms 贝塞尔回弹、眼神追踪、汗珠、连击、爪印粒子，以及 3757 字离线拼音词库。**零联网、零分析、零第三方依赖**。

## 目录结构

```
ios/
├── project.yml                    # XcodeGen 工程描述（App + Keyboard Extension 两个 target）
├── App/                           # 宿主 App：选猫 / 手感测试 / 设置 / AppIcon
├── Keyboard/                      # 键盘扩展：KeyboardViewController、自绘键盘、候选栏、猫咪动效层
├── Shared/                        # 两个 target 共用：词库引擎、矢量绘制、主题、音效、本地化
├── Resources/                     # 离线 TSV 词库 + 3 个 WAV 按键音（打包进扩展 bundle）
└── scripts/build_ipa.sh           # macOS 一键生成工程 / Archive / 导出 IPA
```

## 功能

- **3 套布局**：拼音 9 宫格（左侧动态音节筛选 + 固定音节）、拼音 26 键、英文 26 键，符号面板 + Emoji / 快捷短语面板。
- **猫咪动效**：`CatOverlayView` 基于 `CADisplayLink` 的状态机，双爪调度、回弹贝塞尔、瞳孔插值、汗珠、30/50/100 连击、40 槽爪印对象池、空闲眨眼自动停帧。
- **离线拼音引擎**：`OfflinePinyinEngine` 复用原版三个 TSV（3757 字、短语、Emoji），不依赖系统输入法、不联网。
- **原生预编辑（Native Preedit）**：通过 `UITextDocumentProxy.setMarkedText(_:selectedRange:)` / `unmarkText()` 把正在输入的拼音以组合文本写入宿主输入框；可在「快捷设置」中关闭以兼容对 marked text 支持不佳的宿主控件。
- **按键反馈**：`CatSoundEngine` —— 自定义 WAV 走 System Sound Services，也可切换为标准系统键盘点击音（`UIDevice.playInputClick()` + `UIInputViewAudioFeedback`）；触感用预热的 `UIImpactFeedbackGenerator`（字母轻、删除/空格/确认中）。
- **隐私捂眼**：iOS 在安全文本字段（`isSecureTextEntry` / `SecureField`）会自动切回系统键盘；对未被标记的自定义敏感输入框，可在键盘「快捷设置」手动开启隐私捂眼（猫咪双手捂眼、不绘制爪位与爪印）。
- **主题 / 语言**：浅色 / 深色主题，中文 / English 界面。

## 环境要求

- 想直接拿到 IPA：**不需要本地 Mac**，仓库已配置 GitHub Actions（`macos-15` runner），每次推送 `ios/**` 自动编译并产出未签名 IPA（见下一节）。
- 想本地编译或签名：macOS + Xcode 15 及以上，以及 [XcodeGen](https://github.com/yonaskolb/XcodeGen)（`brew install xcodegen`）。
- Apple 开发者签名（二选一）：
  - **付费 Apple Developer Program（$99/年）**：App Group `group.com.catime.keyboard` + Ad-hoc / TestFlight / App Store，证书有效期 1 年、Ad-hoc 可注册 100 台设备。
  - **免费 Apple ID（Personal Team）**：每 7 天需重签，最多 3 台设备 / 3 个侧载 App（主 App + 键盘扩展占 2 个槽位）。若 Xcode 报 `doesn't include the App Groups capability`，删除 `App/CatKeyboard.entitlements` 和 `Keyboard/CatKeyboardExtension.entitlements` 里的 `com.apple.security.application-groups` 后即可编译安装；此时宿主 App 与键盘各自本地保存设置，不同步，其余功能不受影响。

## 云端自动构建（GitHub Actions）

工作流文件：`.github/workflows/build-ios.yml`。触发条件：推送到 `main` 且改动涉及 `ios/**` 或工作流本身；也可在 Actions 页手动 `workflow_dispatch`。流程为 `xcodegen generate` → `xcodebuild`（iphoneos Release，`CODE_SIGNING_ALLOWED=NO`）→ 打包 `Payload/CatKeyboard.app`（内嵌 `PlugIns/CatKeyboardExtension.appex`）→ 上传产物。

每次构建产出两处可下载文件：

- **Releases**：`ios-build-<run_number>` 预发布标签，内含 `CatKeyboard-unsigned.ipa`（约 0.9 MB）
- **Actions → 对应 run → Artifacts**：`CatKeyboard-unsigned-ipa-<run_number>`

该 IPA 为 **arm64 未签名包**，在 Windows 上用 Sideloadly / AltStore 重签即可安装到未越狱设备（免费 Apple ID 每 7 天续签；付费证书可签发 1 年）。重签时不要勾选移除扩展，否则设置里看不到猫咪输入法。

## 编译与导出 IPA（付费账号，本地 Mac）

```bash
cd ios
export TEAM_ID=你的10位TeamID
export EXPORT_METHOD=development   # development | ad-hoc | app-store
./scripts/build_ipa.sh
```

产物位于 `ios/build/ipa/CatKeyboard.ipa`。首次构建前请在开发者后台注册：

1. App Group：`group.com.catime.keyboard`
2. App ID：`com.catime.keyboard.app` 与 `com.catime.keyboard.app.Keyboard`，并为两者启用上面的 App Group

## 真机安装与启用

1. iOS 16+ 需在「设置 → 隐私与安全性 → 开发者模式」打开并重启。
2. 用 Xcode 直接 Run 到设备，或用 Sideloadly / AltStore / SideStore 对 IPA 重签安装。**Sideloadly 务必不要勾选 "remove app extensions (PlugIns)"**，否则键盘扩展会被删掉。
3. 「设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → 猫咪输入法」。
4. 可选开启「允许完全访问」以同步宿主 App 设置（无完全访问时词库仍从扩展 bundle 离线加载，可正常打字）。
5. 任意输入框长按地球图标切换到猫咪输入法。

## iOS 平台边界

| 项目 | 说明 |
|---|---|
| 安全输入框 | 系统强制使用原生键盘，第三方键盘不会显示；手动「隐私捂眼」只针对未标记的自定义敏感输入框 |
| 原生预编辑 | 依赖宿主控件对 marked text 的实现；网页输入框、Flutter/RN 自绘输入框等若有重影或光标异常，关闭「原生预编辑」即可 |
| 按键音 | 自定义 WAV 走 System Sound Services（单声道、受静音开关影响）；系统按键音受「设置 → 声音 → 按键音」控制 |
| 内存 | 扩展内存上限较紧，本项目纯矢量绘制 + 约 4.8MB 资源，扩展实际占用很小 |

## 许可证 / 来源

词库、音效与矢量造型来自 `maobao-ai/cat-keyboard`（作者自有项目）。
