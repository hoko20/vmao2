import UIKit

/// Settings / layouts / cats side panels, quanpin-card style:
/// rounded white (or dark) cards in a vertical stack, whole
/// card tappable.
enum QKSidePanels {

    static func cardContainer() -> UIScrollView {
        let scroll = UIScrollView()
        scroll.showsVerticalScrollIndicator = false
        scroll.alwaysBounceVertical = true
        return scroll
    }

    static func card(title: String, subtitle: String? = nil,
                     preview: UIView? = nil,
                     colors: CatKeyboardColors,
                     dark: Bool,
                     onTap: @escaping () -> Void) -> UIControl {
        let card = UIControl()
        card.backgroundColor = dark ? UIColor(hex: "#2A2D36") : .white
        card.layer.cornerRadius = 12

        let label = UILabel()
        label.text = title
        label.font = UIFont.systemFont(ofSize: 15, weight: .medium)
        label.textColor = dark ? UIColor(hex: "#F2F4F8") : UIColor(hex: "#1C1D21")
        label.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(label)

        if let subtitle {
            let sub = UILabel()
            sub.text = subtitle
            sub.font = UIFont.systemFont(ofSize: 12.5)
            sub.textColor = dark ? UIColor(hex: "#9AA0AC") : UIColor(hex: "#6B7280")
            sub.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(sub)
            NSLayoutConstraint.activate([
                sub.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
                sub.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 3),
                sub.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12)
            ])
        }
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            label.topAnchor.constraint(equalTo: card.topAnchor, constant: 12)
        ])

        if let preview {
            preview.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(preview)
            NSLayoutConstraint.activate([
                preview.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
                preview.centerYAnchor.constraint(equalTo: card.centerYAnchor),
                preview.widthAnchor.constraint(equalToConstant: 52),
                preview.heightAnchor.constraint(equalToConstant: 52)
            ])
        }

        card.heightAnchor.constraint(equalToConstant: subtitle == nil ? 44 : 60)
            .isActive = true

        card.tapAction = onTap
        return card
    }

    @discardableResult
    static func stack(in scroll: UIScrollView, cards: [UIView]) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: cards)
        stack.axis = .vertical
        stack.spacing = 8
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 8, left: 8, bottom: 12, right: 8)
        scroll.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scroll.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            stack.widthAnchor.constraint(equalTo: scroll.widthAnchor, constant: -16)
        ])
        return stack
    }

    // MARK: settings tiles

    /// One slider card (quanpin gear-slider style): label + value
    /// text + UISlider; onChange writes straight to the store.
    static func sliderRow(title: String, value: Double,
                          lower: Double, upper: Double,
                          dark: Bool,
                          format: @escaping (Double) -> String,
                          onChange: @escaping (Double) -> Void) -> UIView {
        let card = UIView()
        card.backgroundColor = dark ? UIColor(hex: "#2A2D36") : UIColor(hex: "#FFFFFF")
        card.layer.cornerRadius = 12
        let label = UILabel()
        label.text = "\(title) · \(format(value))"
        label.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        label.textColor = dark ? UIColor(hex: "#F2F4F8") : UIColor(hex: "#1C1D21")
        label.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(label)
        let slider = UISlider()
        slider.minimumValue = Float(lower)
        slider.maximumValue = Float(upper)
        slider.value = Float(value)
        slider.tintColor = UIColor(hex: "#E5587B")
        slider.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(slider)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            label.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            slider.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            slider.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            slider.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 4),
            slider.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8)
        ])
        slider.isContinuous = true
        slider.addAction(UIAction { [weak label, weak slider] _ in
            guard let slider else { return }
            let v = Double(slider.value)
            label?.text = "\(title) · \(format(v))"
            onChange(v)
        }, for: .valueChanged)
        card.heightAnchor.constraint(equalToConstant: 62).isActive = true
        return card
    }

    static func settingsPanel(colors: CatKeyboardColors, dark: Bool,
                              copy: LocalizedCopy,
                              onTapTile: @escaping (String) -> Void,
                              onSwitch: @escaping (String, Bool) -> Void,
                              onHeightChange: @escaping (Double) -> Void,
                              onHapticChange: @escaping (Double) -> Void) -> UIView {
        let store = CatSkinStore.shared

        func switchRow(_ title: String, _ id: String, isOn: Bool) -> UIView {
            let row = UIControl()
            row.backgroundColor = dark ? UIColor(hex: "#2A2D36") : UIColor(hex: "#FFFFFF")
            row.layer.cornerRadius = 12
            let label = UILabel()
            label.text = title
            label.font = UIFont.systemFont(ofSize: 14.5, weight: .medium)
            label.textColor = dark ? UIColor(hex: "#F2F4F8") : UIColor(hex: "#1C1D21")
            label.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(label)
            let sw = UISwitch()
            sw.isOn = isOn
            sw.onTintColor = UIColor(hex: "#E5587B")
            sw.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(sw)
            NSLayoutConstraint.activate([
                row.heightAnchor.constraint(equalToConstant: 50),
                label.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                sw.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                sw.centerYAnchor.constraint(equalTo: row.centerYAnchor)
            ])
            sw.addAction(UIAction { [weak sw] _ in
                onSwitch(id, sw?.isOn ?? false)
            }, for: .valueChanged)
            // Tapping the row itself also flips the switch.
            row.tapAction = { [weak sw] in
                sw?.setOn(!(sw?.isOn ?? false), animated: true)
                onSwitch(id, !(sw?.isOn ?? false))
            }
            return row
        }

        func valueRow(_ title: String, _ value: String, _ id: String) -> UIView {
            let row = UIControl()
            row.backgroundColor = dark ? UIColor(hex: "#2A2D36") : UIColor(hex: "#FFFFFF")
            row.layer.cornerRadius = 12
            let label = UILabel()
            label.text = title
            label.font = UIFont.systemFont(ofSize: 14.5, weight: .medium)
            label.textColor = dark ? UIColor(hex: "#F2F4F8") : UIColor(hex: "#1C1D21")
            let valueLabel = UILabel()
            valueLabel.text = value
            valueLabel.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
            valueLabel.textColor = UIColor(hex: "#E5587B")
            let chevron = UILabel()
            chevron.text = "›"
            chevron.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
            chevron.textColor = dark ? UIColor(hex: "#6E7480") : UIColor(hex: "#B7BDC8")
            for sub in [label, valueLabel, chevron] {
                sub.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(sub)
            }
            NSLayoutConstraint.activate([
                row.heightAnchor.constraint(equalToConstant: 50),
                label.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                chevron.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                chevron.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                valueLabel.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -8),
                valueLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor)
            ])
            row.tapAction = { onTapTile(id) }
            return row
        }

        let layoutMode = store.layoutMode
        var cards: [UIView] = []
        cards.append(switchRow(copy.setSound, "sound", isOn: store.isSoundEnabled))
        cards.append(switchRow(copy.setHaptic, "haptic", isOn: store.isHapticEnabled))
        cards.append(switchRow(copy.setTheme, "theme", isOn: store.isDarkMode))
        cards.append(switchRow(copy.setPrivacy, "privacy", isOn: store.isPrivacyMode))
        cards.append(switchRow(copy.setPreedit, "preedit", isOn: store.isNativePreeditEnabled))
        cards.append(switchRow(copy.setSystemClick, "systemClick", isOn: store.isSystemClickEnabled))
        cards.append(valueRow("界面语言", AppStrings.uiLangLabel(store.uiLanguage), "uiLang"))
        cards.append(valueRow("键盘布局", layoutMode.titleZh, "layout"))
        cards.append(valueRow("按键音色包",
                              store.catSoundPack == "bright" ? "清脆" : "标准",
                              "soundPack"))
        cards.append(valueRow("剪贴板历史",
                              store.clipboardHistory.isEmpty
                                  ? "空"
                                  : "\(store.clipboardHistory.count) 条",
                              "clipboard"))
        cards.append(valueRow(copy.setOpenSettings, "›", "openSettings"))
        cards.append(sliderRow(title: "键盘高度", value: store.keyboardHeight > 0
                                   ? store.keyboardHeight : 302,
                               lower: 260, upper: 360, dark: dark,
                               format: { "\(Int($0))pt" }) { onHeightChange($0) })
        cards.append(sliderRow(title: "震动强度", value: store.hapticIntensity,
                               lower: 0.1, upper: 1.0, dark: dark,
                               format: { "\(Int($0 * 100))%" }) { onHapticChange($0) })

        let scroll = cardContainer()
        stack(in: scroll, cards: cards)
        return scroll
    }

    // MARK: layouts

    static func layoutsPanel(colors: CatKeyboardColors, dark: Bool,
                             copy: LocalizedCopy,
                             current: KeyboardLayoutMode,
                             onTapLayout: @escaping (KeyboardLayoutMode) -> Void) -> UIView {
        let cards = KeyboardLayoutMode.allCases.map { mode -> UIControl in
            let isCurrent = mode == current
            let badge = isCurrent ? copy.badgeCurrent : copy.badgeSwitch
            let card = card(title: "\(mode.titleZh) · \(badge)",
                            colors: colors, dark: dark) {
                onTapLayout(mode)
            }
            if isCurrent {
                card.layer.borderWidth = 1.5
                card.layer.borderColor = colors.firstCandidateBg.cgColor
            }
            return card
        }
        let scroll = cardContainer()
        stack(in: scroll, cards: cards)
        return scroll
    }

    // MARK: cats

    static func catsPanel(colors: CatKeyboardColors, dark: Bool,
                          copy: LocalizedCopy,
                          current: CatSkin,
                          onTapCat: @escaping (CatSkin) -> Void) -> UIView {
        let cards = CatSkin.allCases.map { skin -> UIControl in
            let isCurrent = skin == current
            let badge = isCurrent ? copy.badgeCurrent : copy.badgeSwitch
            let preview = MiniCatPreviewView(skin: skin, isDarkMode: dark)
            let card = card(title: "\(skin.displayName) · \(badge)",
                            preview: preview,
                            colors: colors, dark: dark) {
                onTapCat(skin)
            }
            if isCurrent {
                card.layer.borderWidth = 1.5
                card.layer.borderColor = colors.firstCandidateBg.cgColor
            }
            return card
        }
        let scroll = cardContainer()
        stack(in: scroll, cards: cards)
        return scroll
    }
}

/// Tap closure storage for cards / candidate pills: wires the
/// target-action on assignment (UIControl.addAction clashes with
/// the iOS 14 API of the same name, hence the tapAction name).
extension UIControl {
    private static var tapActionKey: UInt8 = 0
    var tapAction: (() -> Void)? {
        get {
            objc_getAssociatedObject(self, &UIControl.tapActionKey) as? (() -> Void)
        }
        set {
            objc_setAssociatedObject(self, &UIControl.tapActionKey, newValue,
                                     .OBJC_ASSOCIATION_COPY)
            removeTarget(self, action: nil, for: .touchUpInside)
            addTarget(self, action: #selector(fireTapAction), for: .touchUpInside)
        }
    }

    @objc func fireTapAction() {
        tapAction?()
    }
}
