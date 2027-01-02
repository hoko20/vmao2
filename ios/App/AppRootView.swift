import SwiftUI
import UIKit

// MARK: - Bridging

/// Live vector cat preview inside SwiftUI (the MiniCatPreviewView is
/// a CoreGraphics UIView shared with the keyboard panel).
struct CatMiniPreview: UIViewRepresentable {
    let skin: CatSkin
    let dark: Bool

    func makeUIView(context: Context) -> MiniCatPreviewView {
        MiniCatPreviewView(skin: skin, isDarkMode: dark)
    }

    func updateUIView(_ uiView: MiniCatPreviewView, context: Context) {
        // skin/dark are fixed at init; SwiftUI recreates via .id().
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&value)
        let r, g, b, a: Double
        if hex.count == 8 {
            a = Double((value >> 24) & 0xFF) / 255
            r = Double((value >> 16) & 0xFF) / 255
            g = Double((value >> 8) & 0xFF) / 255
            b = Double(value & 0xFF) / 255
        } else {
            a = 1
            r = Double((value >> 16) & 0xFF) / 255
            g = Double((value >> 8) & 0xFF) / 255
            b = Double(value & 0xFF) / 255
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

/// Write-through settings mirror: @Published state persists into the
/// CatSkinStore (shared with the keyboard via App Group / defaults).
final class AppSettingsModel: ObservableObject {
    @Published var dark: Bool = CatSkinStore.shared.isDarkMode {
        didSet { CatSkinStore.shared.isDarkMode = dark }
    }
    @Published var skin: CatSkin = CatSkinStore.shared.skin {
        didSet { CatSkinStore.shared.skin = skin }
    }
    @Published var sound: Bool = CatSkinStore.shared.isSoundEnabled {
        didSet { CatSkinStore.shared.isSoundEnabled = sound }
    }
    @Published var haptic: Bool = CatSkinStore.shared.isHapticEnabled {
        didSet { CatSkinStore.shared.isHapticEnabled = haptic }
    }
    @Published var systemClick: Bool = CatSkinStore.shared.isSystemClickEnabled {
        didSet { CatSkinStore.shared.isSystemClickEnabled = systemClick }
    }
    @Published var preedit: Bool = CatSkinStore.shared.isNativePreeditEnabled {
        didSet { CatSkinStore.shared.isNativePreeditEnabled = preedit }
    }
    @Published var privacy: Bool = CatSkinStore.shared.isPrivacyMode {
        didSet { CatSkinStore.shared.isPrivacyMode = privacy }
    }
    @Published var uiLanguage: UiLanguage = CatSkinStore.shared.uiLanguage {
        didSet { CatSkinStore.shared.uiLanguage = uiLanguage }
    }
    @Published var layoutMode: KeyboardLayoutMode = CatSkinStore.shared.layoutMode {
        didSet { CatSkinStore.shared.layoutMode = layoutMode }
    }
    @Published var keyboardHeight: Double = {
        let v = CatSkinStore.shared.keyboardHeight
        return v > 0 ? v : 302
    }() {
        didSet { CatSkinStore.shared.keyboardHeight = keyboardHeight }
    }
    @Published var hapticIntensity: Double = CatSkinStore.shared.hapticIntensity {
        didSet { CatSkinStore.shared.hapticIntensity = hapticIntensity }
    }
}

// MARK: - Root

struct RootView: View {
    @StateObject private var model = AppSettingsModel()
    private let copy = AppStrings.current()

    var body: some View {
        NavigationStack {
            HomeView(model: model, copy: copy)
                .navigationTitle(copy.appTitle)
                .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(model.dark ? .dark : .light)
    }
}

// MARK: - Home (Tactly-style card hub: EntryPage → HomeStudio)

struct HomeView: View {
    @ObservedObject var model: AppSettingsModel
    let copy: LocalizedCopy

    var body: some View {
        let dark = model.dark
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                headerCard(dark)
                stepsCard(dark)
                sectionTitle(copy.chooseCatTitle)
                catsCard(dark)
                sectionTitle(copy.playgroundTitle)
                playgroundCard(dark)
                sectionTitle(copy.panelSettings)
                settingsCard(dark)
                footerNote(dark)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .scrollContentBackground(.hidden)
        .background(dark ? Color(hex: "#17191F") : Color(hex: "#F2F4F8"))
    }

    // MARK: sections

    private func headerCard(_ dark: Bool) -> some View {
        glassCard(dark) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(copy.appTitle)
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(dark ? Color(hex: "#F2F4F8") : Color(hex: "#1C1D21"))
                    Text(copy.appSubtitle)
                        .font(.system(size: 12.5))
                        .foregroundStyle(dark ? Color(hex: "#9AA0AC") : Color(hex: "#6B7280"))
                }
                Spacer()
                CatMiniPreview(skin: model.skin, dark: dark)
                    .frame(width: 84, height: 84)
                    .id("\(model.skin)-\(dark)")
            }
            .padding(16)
        }
    }

    private func stepsCard(_ dark: Bool) -> some View {
        glassCard(dark) {
            VStack(alignment: .leading, spacing: 10) {
                stepRow(copy.step1Title, copy.step1Desc)
                stepRow(copy.step2Title, copy.step2Desc)
                stepRow(copy.step3Title, copy.step3Desc)
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Text(copy.setOpenSettings)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(Color(hex: "#E5587B"),
                                    in: RoundedRectangle(cornerRadius: 10))
                }
            }
            .padding(16)
        }
    }

    private func stepRow(_ title: String, _ desc: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(Color(hex: "#E5587B"))
            Text(desc)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
    }

    private func catsCard(_ dark: Bool) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8),
                            GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(CatSkin.allCases, id: \.self) { skin in
                let selected = model.skin == skin
                Button {
                    model.skin = skin
                } label: {
                    VStack(spacing: 6) {
                        CatMiniPreview(skin: skin, dark: dark)
                            .frame(width: 64, height: 64)
                            .id("\(skin)-\(dark)")
                        Text(AppStrings.catName(skin, copy.lang))
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(selected
                                ? Color(hex: "#E5587B")
                                : (dark ? Color(hex: "#F2F4F8") : Color(hex: "#1C1D21")))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(selected
                        ? Color(hex: "#E5587B").opacity(0.14)
                        : (dark ? Color(hex: "#2A2D36") : Color(hex: "#FFFFFF")),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(selected
                                ? Color(hex: "#E5587B")
                                : Color.clear, lineWidth: 1.5)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func playgroundCard(_ dark: Bool) -> some View {
        glassCard(dark) {
            VStack(alignment: .leading, spacing: 8) {
                Text(copy.playgroundHint)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                TextField("点这里试试猫咪键盘…", text: .constant(""))
                    .textFieldStyle(.roundedBorder)
                SecureField("密码输入框（系统自动接管）", text: .constant(""))
                    .textFieldStyle(.roundedBorder)
                Text(copy.privacyNote)
                    .font(.system(size: 11))
                    .foregroundStyle(Color(hex: "#E5587B"))
            }
            .padding(16)
        }
    }

    private func settingsCard(_ dark: Bool) -> some View {
        glassCard(dark) {
            VStack(spacing: 0) {
                toggleRow(copy.setSound, model.sound) { model.sound = $0 }
                toggleRow(copy.setHaptic, model.haptic) { model.haptic = $0 }
                toggleRow(copy.setSystemClick, model.systemClick) { model.systemClick = $0 }
                toggleRow(copy.setPreedit, model.preedit) { model.preedit = $0 }
                toggleRow(copy.setPrivacy, model.privacy) { model.privacy = $0 }
                pickerRow(copy.setUiLang, selection: Binding(
                    get: { model.uiLanguage }, set: { model.uiLanguage = $0 })) {
                    Text("自动").tag(UiLanguage.auto)
                    Text("英文").tag(UiLanguage.en)
                    Text("中文").tag(UiLanguage.zh)
                }
                pickerRow(copy.panelLayouts, selection: Binding(
                    get: { model.layoutMode }, set: { model.layoutMode = $0 })) {
                    ForEach(KeyboardLayoutMode.allCases, id: \.self) { mode in
                        Text(mode.titleZh).tag(mode)
                    }
                }
                sliderRow("键盘高度", value: Binding(
                    get: { model.keyboardHeight }, set: { model.keyboardHeight = $0 }),
                    range: 260...360) { "\(Int($0))pt" }
                sliderRow("震动强度", value: Binding(
                    get: { model.hapticIntensity }, set: { model.hapticIntensity = $0 }),
                    range: 0.1...1.0) { "\(Int($0 * 100))%" }
                toggleRow("深色模式", model.dark) { model.dark = $0 }
            }
            .padding(.vertical, 4)
        }
    }

    private func toggleRow(_ title: String, _ isOn: Bool,
                           onChange: @escaping (Bool) -> Void) -> some View {
        Toggle(title, isOn: Binding(get: { isOn }, set: onChange))
            .font(.system(size: 14))
            .tint(Color(hex: "#E5587B"))
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
    }

    private func pickerRow<V: Hashable, Content: View>(_ title: String,
                                                       selection: Binding<V>,
                                                       @ViewBuilder options: () -> Content)
        -> some View {
        HStack {
            Text(title).font(.system(size: 14))
            Spacer()
            Picker(title, selection: selection) { options() }
                .pickerStyle(.menu)
                .tint(Color(hex: "#E5587B"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func sliderRow(_ title: String, value: Binding<Double>,
                           range: ClosedRange<Double>,
                           format: @escaping (Double) -> String) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text("\(title) · \(format(value.wrappedValue))")
                    .font(.system(size: 14, weight: .medium))
                Spacer()
            }
            Slider(value: value, in: range)
                .tint(Color(hex: "#E5587B"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(Color(hex: "#353942"))
            .padding(.leading, 4)
    }

    private func footerNote(_ dark: Bool) -> some View {
        Text("完全离线：词库、动效与音效都在本机，不联网、不收集任何按键内容。")
            .font(.system(size: 11))
            .foregroundStyle(dark ? Color(hex: "#6E7480") : Color(hex: "#9AA0AC"))
            .frame(maxWidth: .infinity)
    }

    // MARK: Liquid Glass chrome (iOS 26; material fallback)

    @ViewBuilder
    private func glassCard<Content: View>(_ dark: Bool,
                                          @ViewBuilder content: () -> Content)
        -> some View {
        if #available(iOS 26.0, *) {
            content()
                .glassEffect(.regular,
                             in: RoundedRectangle(cornerRadius: 18,
                                                  style: .continuous))
        } else {
            content()
                .background(.regularMaterial,
                            in: RoundedRectangle(cornerRadius: 18,
                                                 style: .continuous))
        }
    }
}
