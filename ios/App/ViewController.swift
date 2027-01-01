import UIKit

/// Host App settings & play-test screen, matching the Android MainActivity UX.
final class ViewController: UIViewController {

    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private let heroCat = HeroCatView()
    private var copy: LocalizedCopy = AppStrings.current()

    private let playField = UITextField()
    private let secureField = UITextField()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(hex: "#F5F6F9")
        title = "CatIME"

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 14
        view.addSubview(scrollView)
        scrollView.addSubview(stack)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -32)
        ])

        render()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        copy = AppStrings.current()
        render()
    }

    private func render() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        view.backgroundColor = CatSkinStore.shared.isDarkMode ? UIColor(hex: "#1C1E24") : UIColor(hex: "#F5F6F9")
        heroCat.skin = CatSkinStore.shared.skin
        heroCat.darkMode = CatSkinStore.shared.isDarkMode
        stack.addArrangedSubview(heroCat)

        stack.addArrangedSubview(makeHeaderCard())

        let catTitle = makeSectionTitle(copy.chooseCatTitle)
        stack.addArrangedSubview(catTitle)
        let catsRow = UIStackView()
        catsRow.axis = .horizontal
        catsRow.spacing = 8
        catsRow.distribution = .fillEqually
        for skin in CatSkin.allCases {
            catsRow.addArrangedSubview(makeCatCard(skin))
        }
        stack.addArrangedSubview(catsRow)

        stack.addArrangedSubview(makeSectionTitle(copy.playgroundTitle))
        stack.addArrangedSubview(makePlaygroundCard())

        stack.addArrangedSubview(makeSectionTitle(copy.panelSettings))
        stack.addArrangedSubview(makeSettingsCard())

        stack.addArrangedSubview(makeSectionTitle("快速开启 / Quick Start"))
        stack.addArrangedSubview(makeStepsCard())
    }

    private func makeHeaderCard() -> UIView {
        let card = UIView()
        card.backgroundColor = .white
        card.layer.cornerRadius = 14
        let title = UILabel()
        title.text = copy.appTitle
        title.font = UIFont.boldSystemFont(ofSize: 24)
        title.textColor = UIColor(hex: "#1C1D21")
        let sub = UILabel()
        sub.text = copy.appSubtitle
        sub.font = UIFont.systemFont(ofSize: 12.5)
        sub.textColor = UIColor(hex: "#6B7280")
        sub.numberOfLines = 0
        let col = UIStackView(arrangedSubviews: [title, sub])
        col.axis = .vertical
        col.spacing = 6
        col.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(col)
        NSLayoutConstraint.activate([
            col.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            col.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
            col.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            col.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])
        return card
    }

    private func makeSectionTitle(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = UIFont.boldSystemFont(ofSize: 15)
        label.textColor = UIColor(hex: "#353942")
        return label
    }

    private func makeCatCard(_ skin: CatSkin) -> UIView {
        let selected = CatSkinStore.shared.skin == skin
        let card = UIButton(type: .custom)
        card.backgroundColor = .white
        card.layer.cornerRadius = 12
        card.layer.borderWidth = selected ? 2 : 1
        card.layer.borderColor = (selected ? UIColor(hex: "#E5587B") : UIColor(hex: "#DDE1E8")).cgColor
        let preview = MiniCatPreviewView(skin: skin, isDarkMode: false)
        preview.translatesAutoresizingMaskIntoConstraints = false
        let name = UILabel()
        name.text = AppStrings.catName(skin, copy.lang)
        name.font = UIFont.boldSystemFont(ofSize: 12.5)
        name.textColor = selected ? UIColor(hex: "#E5587B") : UIColor(hex: "#1C1D21")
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

    private func makePlaygroundCard() -> UIView {
        let card = UIView()
        card.backgroundColor = .white
        card.layer.cornerRadius = 14
        let hint = UILabel()
        hint.text = copy.playgroundHint
        hint.font = UIFont.systemFont(ofSize: 12)
        hint.textColor = UIColor(hex: "#6B7280")
        hint.numberOfLines = 0

        playField.placeholder = "Tap here to try Cat Keyboard…"
        playField.borderStyle = .roundedRect
        playField.font = UIFont.systemFont(ofSize: 15)

        secureField.placeholder = "Password field"
        secureField.isSecureTextEntry = true
        secureField.borderStyle = .roundedRect
        secureField.font = UIFont.systemFont(ofSize: 15)

        let note = UILabel()
        note.text = copy.privacyNote
        note.font = UIFont.systemFont(ofSize: 11)
        note.textColor = UIColor(hex: "#E5587B")
        note.numberOfLines = 0

        let col = UIStackView(arrangedSubviews: [hint, playField, secureField, note])
        col.axis = .vertical
        col.spacing = 8
        col.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(col)
        NSLayoutConstraint.activate([
            col.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            col.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
            col.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            col.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14)
        ])
        return card
    }

    private func makeSettingsCard() -> UIView {
        let card = UIView()
        card.backgroundColor = .white
        card.layer.cornerRadius = 14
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
            label.font = UIFont.systemFont(ofSize: 14)
            label.textColor = UIColor(hex: "#1C1D21")
            let sw = ToggleSwitch()
            sw.isOn = getter()
            sw.onTintColor = UIColor(hex: "#E5587B")
            sw.onToggle = { [weak self] isOn in
                setter(isOn)
                // Rebuild on the next runloop tick: render() removes the switch that fired this event.
                DispatchQueue.main.async { self?.render() }
            }
            label.translatesAutoresizingMaskIntoConstraints = false
            sw.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(label)
            row.addSubview(sw)
            NSLayoutConstraint.activate([
                row.heightAnchor.constraint(equalToConstant: 46),
                label.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                sw.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                sw.centerYAnchor.constraint(equalTo: row.centerYAnchor)
            ])
            col.addArrangedSubview(row)
        }

        addSwitch(copy.setSound, { CatSkinStore.shared.isSoundEnabled },
                  { CatSkinStore.shared.isSoundEnabled = $0 })
        addSwitch(copy.setHaptic, { CatSkinStore.shared.isHapticEnabled },
                  { CatSkinStore.shared.isHapticEnabled = $0 })
        addSwitch(copy.setSystemClick, { CatSkinStore.shared.isSystemClickEnabled },
                  { CatSkinStore.shared.isSystemClickEnabled = $0 })
        addSwitch(copy.setPreedit, { CatSkinStore.shared.isNativePreeditEnabled },
                  { CatSkinStore.shared.isNativePreeditEnabled = $0 })
        addSwitch(copy.setTheme, { CatSkinStore.shared.isDarkMode },
                  { CatSkinStore.shared.isDarkMode = $0 })
        addSwitch(copy.setPrivacy, { CatSkinStore.shared.isPrivacyMode },
                  { CatSkinStore.shared.isPrivacyMode = $0 })

        let langRow = UIView()
        let langLabel = UILabel()
        langLabel.text = copy.setUiLang
        langLabel.font = UIFont.systemFont(ofSize: 14)
        let langBtn = UIButton(type: .system)
        langBtn.setTitle(AppStrings.uiLangLabel(store.uiLanguage), for: .normal)
        langBtn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 13)
        langBtn.addTarget(self, action: #selector(cycleLanguage), for: .touchUpInside)
        langLabel.translatesAutoresizingMaskIntoConstraints = false
        langBtn.translatesAutoresizingMaskIntoConstraints = false
        langRow.addSubview(langLabel)
        langRow.addSubview(langBtn)
        NSLayoutConstraint.activate([
            langRow.heightAnchor.constraint(equalToConstant: 46),
            langLabel.leadingAnchor.constraint(equalTo: langRow.leadingAnchor, constant: 14),
            langLabel.centerYAnchor.constraint(equalTo: langRow.centerYAnchor),
            langBtn.trailingAnchor.constraint(equalTo: langRow.trailingAnchor, constant: -14),
            langBtn.centerYAnchor.constraint(equalTo: langRow.centerYAnchor)
        ])
        col.addArrangedSubview(langRow)

        let layoutRow = UIView()
        let layoutLabel = UILabel()
        layoutLabel.text = copy.panelLayouts
        layoutLabel.font = UIFont.systemFont(ofSize: 14)
        let layoutBtn = UIButton(type: .system)
        layoutBtn.setTitle(AppStrings.layoutTitle(store.layoutMode, copy.lang), for: .normal)
        layoutBtn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 13)
        layoutBtn.addTarget(self, action: #selector(cycleLayout), for: .touchUpInside)
        layoutLabel.translatesAutoresizingMaskIntoConstraints = false
        layoutBtn.translatesAutoresizingMaskIntoConstraints = false
        layoutRow.addSubview(layoutLabel)
        layoutRow.addSubview(layoutBtn)
        NSLayoutConstraint.activate([
            layoutRow.heightAnchor.constraint(equalToConstant: 46),
            layoutLabel.leadingAnchor.constraint(equalTo: layoutRow.leadingAnchor, constant: 14),
            layoutLabel.centerYAnchor.constraint(equalTo: layoutRow.centerYAnchor),
            layoutBtn.trailingAnchor.constraint(equalTo: layoutRow.trailingAnchor, constant: -14),
            layoutBtn.centerYAnchor.constraint(equalTo: layoutRow.centerYAnchor)
        ])
        col.addArrangedSubview(layoutRow)

        col.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(col)
        NSLayoutConstraint.activate([
            col.topAnchor.constraint(equalTo: card.topAnchor, constant: 4),
            col.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -4),
            col.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            col.trailingAnchor.constraint(equalTo: card.trailingAnchor)
        ])
        return card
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

    private func makeStepsCard() -> UIView {
        let card = UIView()
        card.backgroundColor = .white
        card.layer.cornerRadius = 14
        let col = UIStackView()
        col.axis = .vertical
        col.spacing = 10
        for (title, desc) in [(copy.step1Title, copy.step1Desc),
                              (copy.step2Title, copy.step2Desc),
                              (copy.step3Title, copy.step3Desc)] {
            let t = UILabel()
            t.text = title
            t.font = UIFont.boldSystemFont(ofSize: 13.5)
            t.textColor = UIColor(hex: "#E5587B")
            let d = UILabel()
            d.text = desc
            d.font = UIFont.systemFont(ofSize: 12)
            d.textColor = UIColor(hex: "#4B5563")
            d.numberOfLines = 0
            let pair = UIStackView(arrangedSubviews: [t, d])
            pair.axis = .vertical
            pair.spacing = 3
            col.addArrangedSubview(pair)
        }
        let btn = UIButton(type: .system)
        btn.setTitle(copy.setOpenSettings, for: .normal)
        btn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 14)
        btn.backgroundColor = UIColor(hex: "#E5587B")
        btn.setTitleColor(.white, for: .normal)
        btn.layer.cornerRadius = 10
        btn.heightAnchor.constraint(equalToConstant: 42).isActive = true
        btn.addTarget(self, action: #selector(openSettings), for: .touchUpInside)
        col.addArrangedSubview(btn)

        col.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(col)
        NSLayoutConstraint.activate([
            col.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            col.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
            col.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            col.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14)
        ])
        return card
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
