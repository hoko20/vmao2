import UIKit

/// Host App settings & play-test screen — modern quanpin-style card
/// layout with iOS 26 Liquid Glass card chrome (painted fallback on
/// earlier systems), matching the Android MainActivity feature set
/// plus the new keyboard-height / haptic-intensity sliders.
final class ViewController: UIViewController {

    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private let heroCat = HeroCatView()
    private var copy: LocalizedCopy = AppStrings.current()

    private let playField = UITextField()
    private let secureField = UITextField()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = copy.appTitle
        render()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        copy = AppStrings.current()
        render()
    }

    // MARK: - Root rendering

    private func render() {
        // Tear down everything (sliders/switches rebuild fresh).
        scrollView.removeFromSuperview()
        view.subviews.forEach { $0.removeFromSuperview() }

        let dark = CatSkinStore.shared.isDarkMode
        view.backgroundColor = dark ? UIColor(hex: "#17191F") : UIColor(hex: "#F2F4F8")

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .onDrag
        view.addSubview(scrollView)

        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 14
        scrollView.addSubview(stack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -28),
            stack.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -32)
        ])

        stack.addArrangedSubview(makeHeaderRow(dark: dark))
        stack.addArrangedSubview(makeStepsCard(dark: dark))

        stack.addArrangedSubview(sectionTitle(copy.chooseCatTitle))
        stack.addArrangedSubview(makeCatsRow(dark: dark))

        stack.addArrangedSubview(sectionTitle(copy.playgroundTitle))
        stack.addArrangedSubview(makePlaygroundCard(dark: dark))

        stack.addArrangedSubview(sectionTitle(copy.panelSettings))
        stack.addArrangedSubview(makeSettingsCard(dark: dark))

        stack.addArrangedSubview(makeFooterNote(dark: dark))
    }

    // MARK: - Sections

    private func makeHeaderRow(dark: Bool) -> UIView {
        let title = UILabel()
        title.text = copy.appTitle
        title.font = .systemFont(ofSize: 28, weight: .bold)
        title.textColor = dark ? UIColor(hex: "#F2F4F8") : UIColor(hex: "#1C1D21")
        let sub = UILabel()
        sub.text = copy.appSubtitle
        sub.font = .systemFont(ofSize: 13)
        sub.textColor = dark ? UIColor(hex: "#9AA0AC") : UIColor(hex: "#6B7280")
        sub.numberOfLines = 0
        let col = UIStackView(arrangedSubviews: [title, sub])
        col.axis = .vertical
        col.spacing = 6

        heroCat.skin = CatSkinStore.shared.skin
        heroCat.darkMode = dark
        heroCat.translatesAutoresizingMaskIntoConstraints = false

        let row = UIView()
        col.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(col)
        row.addSubview(heroCat)
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 96),
            col.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            col.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            col.trailingAnchor.constraint(
                equalTo: heroCat.leadingAnchor, constant: -8),
            heroCat.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -8),
            heroCat.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            heroCat.widthAnchor.constraint(equalToConstant: 92),
            heroCat.heightAnchor.constraint(equalToConstant: 92)
        ])
        return row
    }

    private func sectionTitle(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 15, weight: .bold)
        label.textColor = CatSkinStore.shared.isDarkMode
            ? UIColor(hex: "#C9CEDA") : UIColor(hex: "#353942")
        return label
    }

    private func makeStepsCard(dark: Bool) -> UIView {
        let col = UIStackView()
        col.axis = .vertical
        col.spacing = 10
        for (titleText, desc) in [(copy.step1Title, copy.step1Desc),
                                  (copy.step2Title, copy.step2Desc),
                                  (copy.step3Title, copy.step3Desc)] {
            let t = UILabel()
            t.text = titleText
            t.font = .boldSystemFont(ofSize: 13.5)
            t.textColor = UIColor(hex: "#E5587B")
            let d = UILabel()
            d.text = desc
            d.font = .systemFont(ofSize: 12)
            d.textColor = dark ? UIColor(hex: "#B9BEC9") : UIColor(hex: "#4B5563")
            d.numberOfLines = 0
            let pair = UIStackView(arrangedSubviews: [t, d])
            pair.axis = .vertical
            pair.spacing = 3
            col.addArrangedSubview(pair)
        }
        let btn = UIButton(type: .system)
        btn.setTitle(copy.setOpenSettings, for: .normal)
        btn.titleLabel?.font = .boldSystemFont(ofSize: 14)
        btn.backgroundColor = UIColor(hex: "#E5587B")
        btn.setTitleColor(.white, for: .normal)
        btn.layer.cornerRadius = 10
        btn.heightAnchor.constraint(equalToConstant: 42).isActive = true
        btn.addTarget(self, action: #selector(openSettings), for: .touchUpInside)
        col.addArrangedSubview(btn)
        return glassCard(content: col, dark: dark)
    }

    private func makeCatsRow(dark: Bool) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 8
        row.distribution = .fillEqually
        for skin in CatSkin.allCases {
            row.addArrangedSubview(makeCatCard(skin, dark: dark))
        }
        return row
    }

    private func makeCatCard(_ skin: CatSkin, dark: Bool) -> UIView {
        let selected = CatSkinStore.shared.skin == skin
        let card = UIButton(type: .custom)
        card.backgroundColor = dark ? UIColor(hex: "#2A2D36") : .white
        card.layer.cornerRadius = 14
        card.layer.borderWidth = selected ? 2 : 1
        card.layer.borderColor = (selected
            ? UIColor(hex: "#E5587B")
            : (dark ? UIColor(hex: "#3A3E4A") : UIColor(hex: "#DDE1E8"))).cgColor
        let preview = MiniCatPreviewView(skin: skin, isDarkMode: dark)
        preview.translatesAutoresizingMaskIntoConstraints = false
        let name = UILabel()
        name.text = AppStrings.catName(skin, copy.lang)
        name.font = .boldSystemFont(ofSize: 12.5)
        name.textColor = selected ? UIColor(hex: "#E5587B")
            : (dark ? UIColor(hex: "#F2F4F8") : UIColor(hex: "#1C1D21"))
        name.textAlignment = .center
        let col = UIStackView(arrangedSubviews: [preview, name])
        col.axis = .vertical
        col.alignment = .center
        col.spacing = 4
        col.isUserInteractionEnabled = false
        col.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(col)
        NSLayoutConstraint.activate([
            preview.heightAnchor.constraint(equalToConstant: 62),
            preview.widthAnchor.constraint(equalToConstant: 62),
            col.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            col.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
            col.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 4),
            col.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -4)
        ])
        card.tag = CatSkin.allCases.firstIndex(of: skin) ?? 0
        card.addTarget(self, action: #selector(selectCat(_:)), for: .touchUpInside)
        return card
    }

    @objc private func selectCat(_ sender: UIButton) {
        CatSkinStore.shared.skin = CatSkin.allCases[sender.tag]
        render()
    }

    private func makePlaygroundCard(dark: Bool) -> UIView {
        let hint = UILabel()
        hint.text = copy.playgroundHint
        hint.font = .systemFont(ofSize: 12)
        hint.textColor = dark ? UIColor(hex: "#9AA0AC") : UIColor(hex: "#6B7280")
        hint.numberOfLines = 0

        styleField(playField,
                   placeholder: "点这里试试猫咪键盘…",
                   dark: dark)
        styleField(secureField,
                   placeholder: "密码输入框（系统自动接管）",
                   dark: dark)

        let note = UILabel()
        note.text = copy.privacyNote
        note.font = .systemFont(ofSize: 11)
        note.textColor = UIColor(hex: "#E5587B")
        note.numberOfLines = 0

        let col = UIStackView(arrangedSubviews: [hint, playField, secureField, note])
        col.axis = .vertical
        col.spacing = 8
        return glassCard(content: col, dark: dark)
    }

    private func styleField(_ field: UITextField, placeholder: String, dark: Bool) {
        field.placeholder = placeholder
        field.borderStyle = .roundedRect
        field.font = .systemFont(ofSize: 15)
        field.backgroundColor = dark ? UIColor(hex: "#323640") : UIColor(hex: "#F7F8FA")
        field.textColor = dark ? UIColor(hex: "#F2F4F8") : UIColor(hex: "#1C1D21")
    }

    private func makeSettingsCard(dark: Bool) -> UIView {
        let store = CatSkinStore.shared
        let col = UIStackView()
        col.axis = .vertical
        col.spacing = 0

        func addSwitch(_ title: String,
                       _ getter: @escaping () -> Bool,
                       _ setter: @escaping (Bool) -> Void) {
            let row = UIView()
            let label = UILabel()
            label.text = title
            label.font = .systemFont(ofSize: 14)
            label.textColor = dark ? UIColor(hex: "#F2F4F8") : UIColor(hex: "#1C1D21")
            let sw = ToggleSwitch()
            sw.isOn = getter()
            sw.onTintColor = UIColor(hex: "#E5587B")
            sw.onToggle = { [weak self] _ in
                setter(sw.isOn)
                // Rebuild on the next runloop tick: render() removes
                // the switch that fired this event.
                DispatchQueue.main.async { self?.render() }
            }
            label.translatesAutoresizingMaskIntoConstraints = false
            sw.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(label)
            row.addSubview(sw)
            NSLayoutConstraint.activate([
                row.heightAnchor.constraint(equalToConstant: 46),
                label.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                sw.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
                sw.centerYAnchor.constraint(equalTo: row.centerYAnchor)
            ])
            col.addArrangedSubview(row)
        }

        func addValueRow(_ title: String, _ value: String,
                         _ action: Selector) {
            let row = UIView()
            let label = UILabel()
            label.text = title
            label.font = .systemFont(ofSize: 14)
            label.textColor = dark ? UIColor(hex: "#F2F4F8") : UIColor(hex: "#1C1D21")
            let btn = UIButton(type: .system)
            btn.setTitle(value, for: .normal)
            btn.titleLabel?.font = .boldSystemFont(ofSize: 13)
            btn.tintColor = UIColor(hex: "#E5587B")
            btn.addTarget(self, action: action, for: .touchUpInside)
            label.translatesAutoresizingMaskIntoConstraints = false
            btn.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(label)
            row.addSubview(btn)
            NSLayoutConstraint.activate([
                row.heightAnchor.constraint(equalToConstant: 46),
                label.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                btn.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
                btn.centerYAnchor.constraint(equalTo: row.centerYAnchor)
            ])
            col.addArrangedSubview(row)
        }

        func addSlider(_ title: String, value: Double,
                       lower: Double, upper: Double,
                       format: @escaping (Double) -> String,
                       onChange: @escaping (Double) -> Void) {
            let card = UIView()
            let label = UILabel()
            label.text = "\(title) · \(format(value))"
            label.font = .systemFont(ofSize: 14, weight: .medium)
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
                card.heightAnchor.constraint(equalToConstant: 62),
                label.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
                label.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
                slider.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
                slider.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
                slider.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 4)
            ])
            slider.addAction(UIAction { [weak label, weak slider] _ in
                guard let slider else { return }
                let v = Double(slider.value)
                label?.text = "\(title) · \(format(v))"
                onChange(v)
            }, for: .valueChanged)
            col.addArrangedSubview(card)
        }

        addSwitch(copy.setSound, { CatSkinStore.shared.isSoundEnabled },
                  { CatSkinStore.shared.isSoundEnabled = $0 })
        addSwitch(copy.setHaptic, { CatSkinStore.shared.isHapticEnabled },
                  { CatSkinStore.shared.isHapticEnabled = $0 })
        addSwitch(copy.setSystemClick, { CatSkinStore.shared.isSystemClickEnabled },
                  { CatSkinStore.shared.isSystemClickEnabled = $0 })
        addSwitch(copy.setPreedit, { CatSkinStore.shared.isNativePreeditEnabled },
                  { CatSkinStore.shared.isNativePreeditEnabled = $0 })
        addSwitch(copy.setPrivacy, { CatSkinStore.shared.isPrivacyMode },
                  { CatSkinStore.shared.isPrivacyMode = $0 })
        addValueRow(copy.setUiLang,
                    AppStrings.uiLangLabel(store.uiLanguage),
                    #selector(cycleLanguage))
        addValueRow(copy.panelLayouts,
                    AppStrings.layoutTitle(store.layoutMode, copy.lang),
                    #selector(cycleLayout))
        let currentHeight = store.keyboardHeight > 0 ? store.keyboardHeight : 302
        addSlider("键盘高度", value: currentHeight, lower: 260, upper: 360,
                  format: { "\(Int($0))pt" }) {
            CatSkinStore.shared.keyboardHeight = $0
        }
        addSlider("震动强度", value: store.hapticIntensity, lower: 0.1, upper: 1.0,
                  format: { "\(Int($0 * 100))%" }) {
            CatSkinStore.shared.hapticIntensity = $0
        }

        col.translatesAutoresizingMaskIntoConstraints = false
        let wrap = UIView()
        wrap.addSubview(col)
        NSLayoutConstraint.activate([
            col.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 4),
            col.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -4),
            col.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
            col.trailingAnchor.constraint(equalTo: wrap.trailingAnchor)
        ])
        return glassCard(content: wrap, dark: dark)
    }

    @objc private func cycleLanguage() {
        CatSkinStore.shared.uiLanguage = CatSkinStore.shared.uiLanguage.next
        render()
    }

    @objc private func cycleLayout() {
        let all = KeyboardLayoutMode.allCases
        let idx = all.firstIndex(of: CatSkinStore.shared.layoutMode) ?? 0
        CatSkinStore.shared.layoutMode = all[(idx + 1) % all.count]
        render()
    }

    private func makeFooterNote(dark: Bool) -> UILabel {
        let label = UILabel()
        label.text = "完全离线：词库、动效与音效都在本机，不联网、不收集任何按键内容。"
        label.font = .systemFont(ofSize: 11)
        label.textColor = dark ? UIColor(hex: "#6E7480") : UIColor(hex: "#9AA0AC")
        label.textAlignment = .center
        label.numberOfLines = 0
        return label
    }

    // MARK: - Card chrome (iOS 26 Liquid Glass)

    /// iOS 26: Liquid Glass material behind the content; earlier
    /// systems: painted card. Content keeps its own colors.
    private func glassCard(content: UIView, dark: Bool) -> UIView {
        let container = UIView()
        container.layer.cornerRadius = 16
        container.clipsToBounds = true
        if #available(iOS 26.0, *) {
            let glass = UIVisualEffectView(effect: UIGlassEffect())
            glass.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(glass)
            NSLayoutConstraint.activate([
                glass.topAnchor.constraint(equalTo: container.topAnchor),
                glass.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                glass.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                glass.trailingAnchor.constraint(equalTo: container.trailingAnchor)
            ])
        } else {
            container.backgroundColor = dark
                ? UIColor(hex: "#2A2D36") : UIColor(hex: "#FFFFFF")
        }
        content.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: container.topAnchor, constant: 14),
            content.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -14),
            content.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16)
        ])
        return container
    }

    @objc private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

/// UISwitch that forwards value changes through a closure, avoiding fragile tag/path matching.
final class ToggleSwitch: UISwitch {
    var onToggle: ((Bool) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addTarget(self, action: #selector(handleToggle), for: .valueChanged)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        addTarget(self, action: #selector(handleToggle), for: .valueChanged)
    }

    @objc private func handleToggle() { onToggle?(isOn) }
}

final class HeroCatView: UIView {
    var skin: CatSkin = .black { didSet { setNeedsDisplay() } }
    var darkMode: Bool = false { didSet { setNeedsDisplay() } }
    private let drawer = CatVectorDrawer()
    private var blinkWorkItem: DispatchWorkItem?
    private var isBlinking = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap)))
        scheduleBlink()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func tap() {
        let idx = CatSkin.allCases.firstIndex(of: skin) ?? 0
        skin = CatSkin.allCases[(idx + 1) % CatSkin.allCases.count]
        CatSkinStore.shared.skin = skin
    }

    private func scheduleBlink() {
        blinkWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.isBlinking = true
            self.setNeedsDisplay()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.135) { [weak self] in
                self?.isBlinking = false
                self?.setNeedsDisplay()
            }
            self.scheduleBlink()
        }
        blinkWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + Double.random(in: 2.4...4.6), execute: item)
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        drawer.drawCatBodyAndFace(in: ctx, skin: skin,
                                  cx: bounds.midX, cy: bounds.midY, scale: 2.4,
                                  sitScale: 1, expression: isBlinking ? .blink : .normal,
                                  gazeX: 0, gazeY: 0, isDarkMode: darkMode)
    }
}
