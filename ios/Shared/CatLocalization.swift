import Foundation

struct LocalizedCopy {
    let lang: UiLanguage
    let appTitle: String
    let appSubtitle: String
    let step1Title: String
    let step1Desc: String
    let step2Title: String
    let step2Desc: String
    let step3Title: String
    let step3Desc: String
    let chooseCatTitle: String
    let playgroundTitle: String
    let playgroundHint: String
    let privacyNote: String
    let panelLayouts: String
    let panelSettings: String
    let panelCats: String
    let panelEmoji: String
    let badgeCurrent: String
    let badgeSwitch: String
    let setSound: String
    let setHaptic: String
    let setTheme: String
    let setUiLang: String
    let setPrivacy: String
    let setPreedit: String
    let setSystemClick: String
    let setOpenSettings: String
    let stateOn: String
    let stateOff: String
    let stateMuted: String
    let stateDark: String
    let stateLight: String
    let keySend: String
    let keySearch: String
    let keyGo: String
    let keyNext: String
    let keyDone: String
    let keyConfirm: String
    let keySpace: String
    let keyClear: String
    let keySymbols: String
    let keyReturn: String
    let quickPhrases: [String]
}

enum AppStrings {
    static let emojis = [
        "😂", "🤣", "😊", "🥰", "😍", "😘", "😎", "🥳",
        "🐱", "🐈‍⬛", "🐾", "🐶", "🐰", "🐻", "🐼", "🦊",
        "😭", "😤", "😠", "🥺", "😳", "🤔", "😴", "🤯",
        "👍", "👏", "🙏", "💪", "👌", "❤️", "🔥", "✨",
        "🎉", "🌸", "🌙", "☀️", "☕", "🧋", "🍔", "🎂"
    ]

    static func current() -> LocalizedCopy {
        forLang(CatSkinStore.shared.effectiveCopyLanguage)
    }

    static func catName(_ skin: CatSkin, _ lang: UiLanguage) -> String {
        lang == .zh ? skin.displayName : skin.englishName
    }

    static func catTag(_ skin: CatSkin, _ lang: UiLanguage) -> String {
        lang == .zh ? skin.tagZh : skin.tagEn
    }

    static func layoutTitle(_ mode: KeyboardLayoutMode, _ lang: UiLanguage) -> String {
        lang == .zh ? mode.titleZh : mode.titleEn
    }

    static func layoutSubtitle(_ mode: KeyboardLayoutMode, _ lang: UiLanguage) -> String {
        lang == .zh ? mode.subtitleZh : mode.subtitleEn
    }

    static func uiLangLabel(_ pref: UiLanguage) -> String {
        switch pref {
        case .auto: return pref.effective == .zh ? "跟随系统 (中文)" : "Auto (EN)"
        case .en: return "English"
        case .zh: return "简体中文"
        }
    }

    static func forLang(_ lang: UiLanguage) -> LocalizedCopy {
        if lang == .zh {
            return LocalizedCopy(
                lang: .zh,
                appTitle: "猫咪输入法",
                appSubtitle: "纯离线本地输入 · 零联网权限 · 4 只猫咪随时换",
                step1Title: "第 1 步：添加键盘",
                step1Desc: "设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → 猫咪输入法",
                step2Title: "第 2 步：允许完全访问（可选）",
                step2Desc: "打开「允许完全访问」可让宿主 App 的设置同步到键盘；不开启也能离线打字与词库联想",
                step3Title: "第 3 步：切换使用",
                step3Desc: "在任意输入框长按地球图标，选择「猫咪输入法」",
                chooseCatTitle: "选择你的键盘猫咪",
                playgroundTitle: "即时手感测试",
                playgroundHint: "试试快速连打、长按退格生气、或 30 连击…",
                privacyNote: "iOS 在密码框会自动切回系统键盘；若遇到未标记的安全输入框，可在键盘顶栏「设置」手动开启隐私捂眼",
                panelLayouts: "键盘布局",
                panelSettings: "快捷设置",
                panelCats: "选择猫咪",
                panelEmoji: "表情与短语",
                badgeCurrent: "当前使用 ✓",
                badgeSwitch: "切换",
                setSound: "按键音效",
                setHaptic: "按键震动",
                setTheme: "键盘主题",
                setUiLang: "界面语言",
                setPrivacy: "隐私捂眼",
                setPreedit: "原生预编辑",
                setSystemClick: "系统按键音",
                setOpenSettings: "打开系统设置",
                stateOn: "已开启",
                stateOff: "已关闭",
                stateMuted: "已静音",
                stateDark: "深色模式",
                stateLight: "浅色模式",
                keySend: "发送",
                keySearch: "搜索",
                keyGo: "前往",
                keyNext: "下一项",
                keyDone: "完成",
                keyConfirm: "确认",
                keySpace: "空格",
                keyClear: "重输",
                keySymbols: "符号",
                keyReturn: "返回",
                quickPhrases: [
                    "好的收到～", "稍等一下马上到！", "哈哈哈哈哈太好笑了", "辛苦啦！",
                    "在干嘛呢？", "晚安好梦 🌙", "吃了吗？", "喵喵喵 🐾"
                ]
            )
        }
        return LocalizedCopy(
            lang: .en,
            appTitle: "Cat Keyboard",
            appSubtitle: "100% Offline · Zero Internet Permission · 4 Selectable Cats",
            step1Title: "Step 1: Add the Keyboard",
            step1Desc: "Settings → General → Keyboard → Keyboards → Add New Keyboard → Cat Keyboard",
            step2Title: "Step 2: Allow Full Access (Optional)",
            step2Desc: "Enable Full Access to sync host App settings into the keyboard. Offline typing and dictionaries work without it.",
            step3Title: "Step 3: Switch to Cat Keyboard",
            step3Desc: "Long-press the globe key in any text field and select Cat Keyboard",
            chooseCatTitle: "Choose Your Keyboard Cat",
            playgroundTitle: "Live Typing Playground",
            playgroundHint: "Type fast for sweat drops, hold delete for angry eyes, hit 30 combo…",
            privacyNote: "iOS automatically switches to the system keyboard in secure fields. For unmarked custom secure fields, turn on Privacy Shy in the keyboard settings panel.",
            panelLayouts: "Keyboard Layout",
            panelSettings: "Quick Settings",
            panelCats: "Choose Cat",
            panelEmoji: "Emoji & Phrases",
            badgeCurrent: "Active ✓",
            badgeSwitch: "Use",
            setSound: "Key Sound",
            setHaptic: "Haptics",
            setTheme: "Theme",
            setUiLang: "Language",
            setPrivacy: "Privacy Shy",
            setPreedit: "Native Preedit",
            setSystemClick: "System Click",
            setOpenSettings: "Open System Settings",
            stateOn: "On",
            stateOff: "Off",
            stateMuted: "Muted",
            stateDark: "Dark",
            stateLight: "Light",
            keySend: "Send",
            keySearch: "Search",
            keyGo: "Go",
            keyNext: "Next",
            keyDone: "Done",
            keyConfirm: "OK",
            keySpace: "space",
            keyClear: "Clear",
            keySymbols: "#+=",
            keyReturn: "ABC",
            quickPhrases: [
                "Sounds good!", "On my way!", "Haha love it 😂", "Thank you!",
                "What's up?", "Good night 🌙", "Got it 👍", "Meow meow 🐾"
            ]
        )
    }
}
