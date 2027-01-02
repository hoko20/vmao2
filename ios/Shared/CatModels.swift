import UIKit

// MARK: - Hex Color

extension UIColor {
    convenience init(hex: String) {
        let clean = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var rgb: UInt64 = 0
        Scanner(string: clean).scanHexInt64(&rgb)
        let r = CGFloat((rgb >> 16) & 0xFF) / 255.0
        let g = CGFloat((rgb >> 8) & 0xFF) / 255.0
        let b = CGFloat(rgb & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: 1.0)
    }
}

// MARK: - Feedback & Expression

enum KeyFeedbackType {
    case letter, delete, space, action, other
}

enum CatExpression {
    case normal, blink, angryDelete, passwordShy
}

enum CatPosture {
    case idleSit, activeHang
}

enum PawPhase {
    case rest, extending, holding, retracting
}

final class PawState {
    let isRight: Bool
    var phase: PawPhase = .rest
    var elapsedMs: Float = 0
    var targetX: Float = 0
    var targetY: Float = 0
    var tipX: Float = 0
    var tipY: Float = 0
    var whipSign: Float = 1
    var whipStrength: Float = 0

    init(isRight: Bool) { self.isRight = isRight }

    var isBusy: Bool { phase == .extending || phase == .holding }
    var isAnimating: Bool { phase != .rest }

    func strike(tx: Float, ty: Float, anchorX: Float) {
        targetX = tx
        targetY = ty
        phase = .extending
        elapsedMs = 0
        whipSign = tx < anchorX ? -1 : 1
        whipStrength = 1
    }

    func reset() {
        phase = .rest
        elapsedMs = 0
    }
}

final class PawPrintParticle {
    var active = false
    var x: Float = 0
    var y: Float = 0
    var vx: Float = 0
    var vy: Float = 0
    var gravity: Float = 0
    var ageMs: Float = 0
    var lifeMs: Float = 620
    var baseScale: Float = 1
    var rotationDeg: Float = 0
    var angularVel: Float = 0
    var alpha: Float = 1
}

final class SweatDrop {
    var active = false
    var side: Int = -1
    var offsetX: Float = 0
    var offsetY: Float = 0
    var vx: Float = 0
    var vy: Float = 0
    var ageMs: Float = 0
    var lifeMs: Float = 520
    var scale: Float = 1
}

final class ComboPopup {
    var active = false
    var text = ""
    var echoText = ""
    var ageMs: Float = 0
    var lifeMs: Float = 900
}

// MARK: - Cat Skins (1:1 port of CatSkin.kt)

enum CatSkin: String, CaseIterable {
    case black, orange, calico, siamese

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .black: return "小黑猫"
        case .orange: return "大橘猫"
        case .calico: return "三花猫"
        case .siamese: return "暹罗猫"
        }
    }

    var englishName: String {
        switch self {
        case .black: return "Black Cat"
        case .orange: return "Tabby"
        case .calico: return "Calico"
        case .siamese: return "Siamese"
        }
    }

    var tagZh: String {
        switch self {
        case .black: return "经典原版"
        case .orange: return "虎斑胖橘"
        case .calico: return "异色双爪"
        case .siamese: return "挖煤蓝瞳"
        }
    }

    var tagEn: String {
        switch self {
        case .black: return "Classic Shadow"
        case .orange: return "Warm Tabby"
        case .calico: return "Two-Tone Paws"
        case .siamese: return "Sapphire Eyes"
        }
    }

    var bodyColor: UIColor {
        switch self {
        case .black: return UIColor(hex: "#141518")
        case .orange: return UIColor(hex: "#F59D45")
        case .calico: return UIColor(hex: "#FFFDF9")
        case .siamese: return UIColor(hex: "#EFE3D2")
        }
    }

    var outlineColor: UIColor {
        switch self {
        case .black: return UIColor(hex: "#3D424F")
        case .orange: return UIColor(hex: "#C26A1B")
        case .calico: return UIColor(hex: "#2A2D34")
        case .siamese: return UIColor(hex: "#543A2C")
        }
    }

    var needsLightOutline: Bool { self != .black }

    var leftPawColor: UIColor {
        switch self {
        case .black: return UIColor(hex: "#141518")
        case .orange: return UIColor(hex: "#F59D45")
        case .calico: return UIColor(hex: "#F08C3A")
        case .siamese: return UIColor(hex: "#473025")
        }
    }

    var rightPawColor: UIColor {
        switch self {
        case .black: return UIColor(hex: "#141518")
        case .orange: return UIColor(hex: "#F59D45")
        case .calico: return UIColor(hex: "#23252B")
        case .siamese: return UIColor(hex: "#473025")
        }
    }

    var pawPrintColorPrimary: UIColor {
        switch self {
        case .black: return UIColor(hex: "#191A1F")
        case .orange: return UIColor(hex: "#E37D22")
        case .calico: return UIColor(hex: "#EC8232")
        case .siamese: return UIColor(hex: "#543A2C")
        }
    }

    var pawPrintColorSecondary: UIColor {
        switch self {
        case .black: return UIColor(hex: "#191A1F")
        case .orange: return UIColor(hex: "#F59D45")
        case .calico: return UIColor(hex: "#2A2D34")
        case .siamese: return UIColor(hex: "#7A5946")
        }
    }

    var eyeWhiteColor: UIColor {
        switch self {
        case .siamese: return UIColor(hex: "#E6F6FF")
        default: return .white
        }
    }

    var pupilColor: UIColor {
        switch self {
        case .black: return UIColor(hex: "#141518")
        case .orange: return UIColor(hex: "#2A1A0E")
        case .calico: return UIColor(hex: "#1E2026")
        case .siamese: return UIColor(hex: "#1E6EC7")
        }
    }

    var whiskerColor: UIColor {
        switch self {
        case .black: return UIColor(hex: "#B5B9C2")
        case .orange: return UIColor(hex: "#8A4E1A")
        case .calico: return UIColor(hex: "#656B78")
        case .siamese: return UIColor(hex: "#B59E88")
        }
    }

    var blinkLidColor: UIColor {
        switch self {
        case .black: return UIColor(hex: "#D8DCE3")
        case .orange: return UIColor(hex: "#7A4212")
        case .calico: return UIColor(hex: "#383C46")
        case .siamese: return UIColor(hex: "#D8C7B4")
        }
    }

    static func fromId(_ id: String?) -> CatSkin {
        guard let id = id, let skin = CatSkin(rawValue: id) else { return .black }
        return skin
    }
}

enum KeyboardLayoutMode: String, CaseIterable {
    case pinyin9 = "pinyin_9"
    case pinyin26 = "pinyin_26"
    case english26 = "english_26"

    var id: String { rawValue }

    var titleZh: String {
        switch self {
        case .pinyin9: return "拼音 9 宫格"
        case .pinyin26: return "拼音 26 键"
        case .english26: return "英文 26 键"
        }
    }

    var titleEn: String {
        switch self {
        case .pinyin9: return "Pinyin 9-Grid"
        case .pinyin26: return "Pinyin 26-Key"
        case .english26: return "English 26-Key"
        }
    }

    var subtitleZh: String {
        switch self {
        case .pinyin9: return "单手大键 · 左侧音节筛选"
        case .pinyin26: return "标准全键 · 大写字母显示"
        case .english26: return "英文直输 · 双击空格出句号"
        }
    }

    var subtitleEn: String {
        switch self {
        case .pinyin9: return "One-hand T9 · Syllable filter"
        case .pinyin26: return "Full QWERTY · Uppercase keys"
        case .english26: return "Direct QWERTY · Double-space ."
        }
    }

    var isChinese: Bool { self != .english26 }

    static func fromId(_ id: String?) -> KeyboardLayoutMode {
        guard let id = id, let mode = KeyboardLayoutMode(rawValue: id) else { return .pinyin26 }
        return mode
    }
}

enum UiLanguage: String, CaseIterable {
    case auto, en, zh

    var next: UiLanguage {
        switch self {
        case .auto: return .en
        case .en: return .zh
        case .zh: return .auto
        }
    }

    static var systemIsChinese: Bool {
        (Locale.current.languageCode?.lowercased() ?? "en").hasPrefix("zh")
    }

    var effective: UiLanguage {
        self == .auto ? (UiLanguage.systemIsChinese ? .zh : .en) : self
    }
}

// MARK: - Theme Palette (1:1 port of CatKeyboardTheme.kt)

struct CatKeyboardColors {
    let background: UIColor
    let keyBg: UIColor
    let keyPressedBg: UIColor
    let keyText: UIColor
    let keyShadow: UIColor
    let fnKeyBg: UIColor
    let fnKeyPressedBg: UIColor
    let fnKeyText: UIColor
    let actionKeyBg: UIColor
    let actionKeyPressedBg: UIColor
    let actionKeyText: UIColor
    let candidateText: UIColor
    let firstCandidateBg: UIColor
    let firstCandidateText: UIColor
    let pinyinText: UIColor
    let toolbarIcon: UIColor
    let toolbarActivePillBg: UIColor
    let toolbarActiveIcon: UIColor
}

enum CatKeyboardThemes {
    static let light = CatKeyboardColors(
        background: UIColor(hex: "#E8EBF0"),
        keyBg: UIColor(hex: "#FFFFFF"),
        keyPressedBg: UIColor(hex: "#B8BDC6"),
        keyText: UIColor(hex: "#1C1D21"),
        keyShadow: UIColor(hex: "#C7CCD4"),
        fnKeyBg: UIColor(hex: "#AEB5C0"),
        fnKeyPressedBg: UIColor(hex: "#FFFFFF"),
        fnKeyText: UIColor(hex: "#23262B"),
        actionKeyBg: UIColor(hex: "#E5587B"),
        actionKeyPressedBg: UIColor(hex: "#C84364"),
        actionKeyText: UIColor(hex: "#FFFFFF"),
        candidateText: UIColor(hex: "#222429"),
        firstCandidateBg: UIColor(hex: "#EA6586"),
        firstCandidateText: UIColor(hex: "#1A1B1E"),
        pinyinText: UIColor(hex: "#353942"),
        toolbarIcon: UIColor(hex: "#2C2F36"),
        toolbarActivePillBg: UIColor(hex: "#E5587B"),
        toolbarActiveIcon: UIColor(hex: "#FFFFFF")
    )

    static let dark = CatKeyboardColors(
        background: UIColor(hex: "#1C1E24"),
        keyBg: UIColor(hex: "#323640"),
        keyPressedBg: UIColor(hex: "#545B6B"),
        keyText: UIColor(hex: "#F2F4F8"),
        keyShadow: UIColor(hex: "#121318"),
        fnKeyBg: UIColor(hex: "#262A33"),
        fnKeyPressedBg: UIColor(hex: "#474D5C"),
        fnKeyText: UIColor(hex: "#DDE1EB"),
        actionKeyBg: UIColor(hex: "#E5587B"),
        actionKeyPressedBg: UIColor(hex: "#C84364"),
        actionKeyText: UIColor(hex: "#FFFFFF"),
        candidateText: UIColor(hex: "#EDF0F5"),
        firstCandidateBg: UIColor(hex: "#E5587B"),
        firstCandidateText: UIColor(hex: "#FFFFFF"),
        pinyinText: UIColor(hex: "#AAB2C2"),
        toolbarIcon: UIColor(hex: "#D5DAE5"),
        toolbarActivePillBg: UIColor(hex: "#E5587B"),
        toolbarActiveIcon: UIColor(hex: "#FFFFFF")
    )
}

// MARK: - Settings Store (App Group + local fallback)

final class CatSkinStore {
    static let shared = CatSkinStore()

    private let groupDefaults = UserDefaults(suiteName: "group.com.catime.keyboard")
    private let localDefaults = UserDefaults.standard

    private let keySkin = "cat_skin"
    private let keyDarkMode = "dark_mode"
    private let keySoundEnabled = "sound_enabled"
    private let keyHapticEnabled = "haptic_enabled"
    private let keyMuteBT = "mute_on_bluetooth"
    private let keyLayoutMode = "keyboard_layout_mode"
    private let keyPreferredCN = "preferred_cn_layout"
    private let keyUILanguage = "ui_language"
    private let keyPrivacyMode = "privacy_shy_mode"
    private let keyNativePreedit = "native_preedit_enabled"
    private let keySystemClick = "system_click_sound"
    private let keyKeyboardHeight = "keyboard_height"
    private let keyHapticIntensity = "haptic_intensity"
    private let keyClipboard = "clipboard_history"
    private let keySoundPack = "cat_sound_pack"

    private init() {}

    // Full Access off: keyboard extension cannot read App Group, so it falls back to its own container.
    private func readString(_ key: String, default def: String) -> String {
        groupDefaults?.string(forKey: key) ?? localDefaults.string(forKey: key) ?? def
    }

    private func readBool(_ key: String, default def: Bool) -> Bool {
        if let v = groupDefaults?.object(forKey: key) as? Bool { return v }
        if localDefaults.object(forKey: key) != nil { return localDefaults.bool(forKey: key) }
        return def
    }

    private func writeString(_ key: String, value: String) {
        localDefaults.set(value, forKey: key)
        groupDefaults?.set(value, forKey: key)
    }

    private func writeBool(_ key: String, value: Bool) {
        localDefaults.set(value, forKey: key)
        groupDefaults?.set(value, forKey: key)
    }

    private func readDouble(_ key: String, default def: Double) -> Double {
        if let v = groupDefaults?.object(forKey: key) as? NSNumber { return v.doubleValue }
        if localDefaults.object(forKey: key) != nil { return localDefaults.double(forKey: key) }
        return def
    }

    private func writeDouble(_ key: String, value: Double) {
        localDefaults.set(value, forKey: key)
        groupDefaults?.set(value, forKey: key)
    }

    var skin: CatSkin {
        get { CatSkin.fromId(readString(keySkin, default: CatSkin.black.id)) }
        set { writeString(keySkin, value: newValue.id) }
    }

    var uiLanguage: UiLanguage {
        get { UiLanguage(rawValue: readString(keyUILanguage, default: UiLanguage.auto.rawValue)) ?? .auto }
        set { writeString(keyUILanguage, value: newValue.rawValue) }
    }

    var layoutMode: KeyboardLayoutMode {
        get {
            if localDefaults.string(forKey: keyLayoutMode) != nil ||
                groupDefaults?.string(forKey: keyLayoutMode) != nil {
                return KeyboardLayoutMode.fromId(readString(keyLayoutMode, default: ""))
            }
            return UiLanguage.systemIsChinese ? .pinyin26 : .english26
        }
        set {
            writeString(keyLayoutMode, value: newValue.id)
            if newValue.isChinese { writeString(keyPreferredCN, value: newValue.id) }
        }
    }

    var preferredChineseLayout: KeyboardLayoutMode {
        get {
            let mode = KeyboardLayoutMode.fromId(readString(keyPreferredCN, default: KeyboardLayoutMode.pinyin26.id))
            return mode.isChinese ? mode : .pinyin26
        }
    }

    var isDarkMode: Bool {
        get { readBool(keyDarkMode, default: false) }
        set { writeBool(keyDarkMode, value: newValue) }
    }

    var isSoundEnabled: Bool {
        get { readBool(keySoundEnabled, default: true) }
        set { writeBool(keySoundEnabled, value: newValue) }
    }

    var isHapticEnabled: Bool {
        get { readBool(keyHapticEnabled, default: true) }
        set { writeBool(keyHapticEnabled, value: newValue) }
    }

    var isMuteOnBluetooth: Bool {
        // Default OFF: App Store keyboards (Tactly etc.) keep sounds
        // playing over Bluetooth; muting by default just made the key
        // sounds silently disappear for anyone wearing earbuds.
        get { readBool(keyMuteBT, default: false) }
        set { writeBool(keyMuteBT, value: newValue) }
    }

    // iOS has no public API to detect secure text entry from a keyboard extension, and the
    // system already forces the built-in keyboard for secure fields. Manual privacy mode is
    // the compliant fallback for custom (unmarked) sensitive fields.
    var isPrivacyMode: Bool {
        get { readBool(keyPrivacyMode, default: false) }
        set { writeBool(keyPrivacyMode, value: newValue) }
    }

    /// Writes the active pinyin/digit composition into the host field as marked (preedit) text.
    /// Can be turned off for host apps whose custom text views render marked text poorly.
    var isNativePreeditEnabled: Bool {
        get { readBool(keyNativePreedit, default: true) }
        set { writeBool(keyNativePreedit, value: newValue) }
    }

    /// Uses the standard iOS keyboard click (Settings > Sounds > Keyboard Clicks) instead of
    /// the bundled WAV key sounds.
    var isSystemClickEnabled: Bool {
        get { readBool(keySystemClick, default: false) }
        set { writeBool(keySystemClick, value: newValue) }
    }

    // quanpin-parity settings ---------------------------------------------

    /// Root view height in points. 0 = the 302 default; user values are
    /// clamped to 260...360 (the proven iOS 26 dock-safe band).
    var keyboardHeight: Double {
        get {
            let raw = readDouble(keyKeyboardHeight, default: 0)
            return raw > 0 ? min(max(raw, 260), 360) : 0
        }
        set {
            let clamped = newValue > 0 ? min(max(newValue, 260), 360) : 0
            writeDouble(keyKeyboardHeight, value: clamped)
        }
    }

    /// Key-sound timbre pack: "standard" (per-row depth) or
    /// "bright" (a touch higher). Reloads row sounds on change.
    var catSoundPack: String {
        get {
            let v = readString(keySoundPack, default: "standard")
            return v == "bright" ? "bright" : "standard"
        }
        set { writeString(keySoundPack, value: newValue == "bright" ? "bright" : "standard") }
    }

    /// Impact feedback strength, 0.1...1.0 (default 0.75).
    var hapticIntensity: Double {
        get {
            let raw = readDouble(keyHapticIntensity, default: 0.75)
            return min(max(raw, 0.1), 1.0)
        }
        set {
            writeDouble(keyHapticIntensity, value: min(max(newValue, 0.1), 1.0))
        }
    }

    /// Recent pasteboard snapshots (newest first, max 12, no duplicates
    /// of the current head). Reading the pasteboard itself requires
    /// Full Access; the history lives in the shared defaults.
    var clipboardHistory: [String] {
        get { (groupDefaults?.stringArray(forKey: keyClipboard) ?? localDefaults.stringArray(forKey: keyClipboard)) ?? [] }
        set {
            let trimmed = Array(newValue.prefix(12))
            localDefaults.set(trimmed, forKey: keyClipboard)
            groupDefaults?.set(trimmed, forKey: keyClipboard)
        }
    }

    var effectiveCopyLanguage: UiLanguage { uiLanguage.effective }
}
