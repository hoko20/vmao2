import UIKit

/// 1:1 UIKit port of CatKeyboardContainer.kt: toolbar + candidate bar + keyboard + panels + cat overlay.
final class CatKeyboardContainer: UIView {

    var onKeyPressed: ((KeySpec) -> Void)?
    var onCandidateSelected: ((Candidate) -> Void)?
    var onDirectTextInsert: ((String) -> Void)?
    var onLayoutModeChanged: ((KeyboardLayoutMode) -> Void)?
    var onHideKeyboardRequested: (() -> Void)?
    var onOpenSettingsRequested: (() -> Void)?

    private let soundEngine: CatSoundEngine
    private var isDarkMode: Bool { CatSkinStore.shared.isDarkMode }
    private var colors: CatKeyboardColors { isDarkMode ? CatKeyboardThemes.dark : CatKeyboardThemes.light }
    private var copy: LocalizedCopy = AppStrings.current()

    private let headerFrame = UIView()
    private let toolbarRow = UIView()
    private let panelHeaderRow = UIView()
    private let candidateColumn = UIView()
    private let pinyinPreviewLabel = UILabel()
    private let candidateScroll = UIScrollView()
    private let candidateStack = UIStackView()
    private let hideCandidateBtn = UIButton(type: .system)

    private let panelBackBtn = ToolbarIconView(type: .back)
    private let panelTitleLabel = UILabel()
    private let panelHideBtn = ToolbarIconView(type: .hideKb)

    private let bodyStack = UIView()
    let keyboardView: CatKeyboardView
    private let panelScroll = UIScrollView()
    private let panelStack = UIStackView()

    let catOverlay = CatOverlayView()

    private var settingsBtn: ToolbarIconView!
    private var kbBtn: ToolbarIconView!
    private var catBtn: ToolbarIconView!
    private var emojiBtn: ToolbarIconView!
    private var hideBtn: ToolbarIconView!
    private var soundBtn: ToolbarIconView?
    private var toolbarIcons: [ToolbarIconView] = []
    private var activePanel: String? = nil
    private var savedModeBeforeAutoEnglish: KeyboardLayoutMode? = nil

    private var headerHeight: CGFloat = 52
    private var bottomInset: CGFloat = 42
    private var isLandscapeLayout = false

    /// Applies orientation metrics and the bottom reserve owned by the system dock
    /// (globe / dictation). iOS 26 draws that dock inside the extension's own bounds, so the
    /// last `bottomInset` points must never host keys. Layout itself always reads the real
    /// `bounds.height`, so the keyboard can never be left shorter than the space granted.
    func configure(landscape: Bool, bottomInset: CGFloat) {
        let newHeader: CGFloat = landscape ? 44 : 52
        let newScale: CGFloat = landscape ? 0.80 : 0.92
        let safeInset = max(0, bottomInset)
        let changed = abs(headerHeight - newHeader) > 0.5 ||
            abs(self.bottomInset - safeInset) > 0.5 ||
            isLandscapeLayout != landscape
        headerHeight = newHeader
        self.bottomInset = safeInset
        isLandscapeLayout = landscape
        catOverlay.setCatScale(newScale)
        catOverlay.setHeaderHeight(headerHeight)
        if changed {
            keyboardView.setCompactLandscape(landscape)
            if let active = activePanel { showPanel(active) }
        }
        setNeedsLayout()
    }

    init(soundEngine: CatSoundEngine) {
        self.soundEngine = soundEngine
        self.keyboardView = CatKeyboardView(frame: .zero)
        super.init(frame: .zero)
        backgroundColor = colors.background
        clipsToBounds = false
        setupViews()
        applyTheme()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - Setup

    private func setupViews() {
        let landscape = UIScreen.main.bounds.width > UIScreen.main.bounds.height
        headerHeight = landscape ? 44 : 52

        addSubview(headerFrame)
        headerFrame.addSubview(toolbarRow)
        headerFrame.addSubview(panelHeaderRow)
        headerFrame.addSubview(candidateColumn)
        addSubview(bodyStack)
        bodyStack.addSubview(keyboardView)
        bodyStack.addSubview(panelScroll)
        panelScroll.addSubview(panelStack)
        addSubview(catOverlay)

        catOverlay.setHeaderHeight(headerHeight)
        catOverlay.setCatScale(landscape ? 0.80 : 0.92)
        catOverlay.setSkin(CatSkinStore.shared.skin)
        catOverlay.setDarkMode(isDarkMode)
        catOverlay.setPasswordMode(CatSkinStore.shared.isPrivacyMode)

        keyboardView.setCompactLandscape(landscape)
        keyboardView.setLayoutMode(CatSkinStore.shared.layoutMode)
        keyboardView.onKeyTriggered = { [weak self] key, x, y, fb in
            guard let self = self else { return }
            self.soundEngine.playKeySound(fb)
            self.soundEngine.playHaptic(fb)
            self.catOverlay.onKeyStrike(keyX: Float(x), keyY: Float(y + self.headerHeight), type: fb)
            self.onKeyPressed?(key)
        }

        buildToolbar()
        buildPanelHeader()
        buildCandidateColumn()

        panelScroll.isHidden = true
        panelStack.axis = .vertical
        panelStack.spacing = 6
        panelStack.alignment = .fill
        panelStack.translatesAutoresizingMaskIntoConstraints = false
        let contentGuide = panelScroll.contentLayoutGuide
        let frameGuide = panelScroll.frameLayoutGuide
        NSLayoutConstraint.activate([
            panelStack.topAnchor.constraint(equalTo: contentGuide.topAnchor, constant: 4),
            panelStack.leadingAnchor.constraint(equalTo: contentGuide.leadingAnchor, constant: 8),
            panelStack.trailingAnchor.constraint(equalTo: contentGuide.trailingAnchor, constant: -8),
            panelStack.bottomAnchor.constraint(equalTo: contentGuide.bottomAnchor, constant: -6),
            panelStack.widthAnchor.constraint(equalTo: frameGuide.widthAnchor, constant: -16)
        ])

        updateCandidateVisibility()
        refreshLocalization()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width
        // Always derive the key area from the real bounds so rotations and late height
        // changes from iOS resize the keys instead of leaving the keyboard half-empty.
        let usable = max(120, bounds.height - bottomInset)
        let bodyH = max(120, usable - headerHeight)

        headerFrame.frame = CGRect(x: 0, y: 0, width: w, height: headerHeight)
        toolbarRow.frame = headerFrame.bounds
        panelHeaderRow.frame = headerFrame.bounds
        candidateColumn.frame = headerFrame.bounds
        bodyStack.frame = CGRect(x: 0, y: headerHeight, width: w, height: bodyH)
        keyboardView.frame = bodyStack.bounds
        panelScroll.frame = bodyStack.bounds
        catOverlay.frame = bounds
        // Cat sits centered in the free gap between the left logo and the right tool cluster.
        let iconW: CGFloat = 44
        let rightCluster = 4 * iconW + 4
        let catCenter = max(60, (52 + (w - rightCluster)) / 2)
        catOverlay.setCatCenterX(catCenter)

        layoutToolbar()
        layoutPanelHeaderWeights()
        layoutCandidateBar()
    }

    // WeChat-style bar: logo on the left, tool cluster (layout / skin / emoji / hide) on the right.
    private func layoutToolbar() {
        let w = toolbarRow.bounds.width
        let h = toolbarRow.bounds.height
        let iconW: CGFloat = 44
        let iconH: CGFloat = 36
        let y = (h - iconH) / 2

        settingsBtn.frame = CGRect(x: 6, y: y, width: iconW, height: iconH)
        let cluster: [ToolbarIconView] = [kbBtn, catBtn, emojiBtn, hideBtn]
        for (idx, icon) in cluster.enumerated() {
            let x = w - CGFloat(cluster.count - idx) * iconW - 2
            icon.frame = CGRect(x: x, y: y, width: iconW, height: iconH)
        }
        soundBtn?.frame = .zero
    }

    private func layoutPanelHeaderWeights() {
        let w = panelHeaderRow.bounds.width
        let h = panelHeaderRow.bounds.height
        let iconH: CGFloat = 36
        let y = (h - iconH) / 2
        panelBackBtn.frame = CGRect(x: 6, y: y, width: 44, height: iconH)
        panelHideBtn.frame = CGRect(x: w - 46, y: y, width: 44, height: iconH)
        panelTitleLabel.frame = CGRect(x: 56, y: y, width: max(0, w - 108), height: iconH)
    }

    private func layoutCandidateBar() {
        let w = candidateColumn.bounds.width
        pinyinPreviewLabel.frame = CGRect(x: 12, y: 3, width: w - 64, height: 16)
        let hideW: CGFloat = 34
        hideCandidateBtn.frame = CGRect(x: w - hideW - 4, y: 9, width: hideW, height: 34)
        candidateScroll.frame = CGRect(x: 8, y: 15, width: w - hideW - 14, height: 32)
        // Measure from stored widths so the scroll content never depends on Auto Layout timing.
        // The stack itself must be exactly as wide as its buttons (required width constraints),
        // while the scroll view's contentSize may be wider to fill the viewport.
        let stackW = candidateWidths.reduce(CGFloat(0), +) +
            CGFloat(max(0, candidateWidths.count - 1)) * candidateStack.spacing
        candidateStack.frame = CGRect(x: 0, y: 0, width: stackW, height: 32)
        candidateScroll.contentSize = CGSize(width: max(candidateScroll.bounds.width, stackW), height: 32)
    }

    private func buildToolbar() {
        func addIcon(_ type: ToolbarIconView.IconType, action: @escaping () -> Void) -> ToolbarIconView {
            let icon = ToolbarIconView(type: type)
            icon.onTap = { [weak self] in
                self?.soundEngine.playKeySound(.action)
                action()
            }
            toolbarRow.addSubview(icon)
            toolbarIcons.append(icon)
            return icon
        }

        // WeChat-style: the left icon is the quick-panel entry (logo slot), the right cluster
        // holds keyboards / cat skins / emoji / hide. Sound now lives inside the settings panel.
        settingsBtn = addIcon(.settings) { [weak self] in self?.togglePanel("settings") }
        kbBtn = addIcon(.keyboard) { [weak self] in
            guard let self = self else { return }
            if self.activePanel == nil { self.showPanel("layouts") } else { self.showPanel(nil) }
        }
        catBtn = addIcon(.catSkin) { [weak self] in self?.togglePanel("cats") }
        emojiBtn = addIcon(.smile) { [weak self] in self?.togglePanel("emoji") }
        hideBtn = addIcon(.hideKb) { [weak self] in self?.onHideKeyboardRequested?() }
        syncKeyboardIconBadge()
    }

    private func buildPanelHeader() {
        panelBackBtn.onTap = { [weak self] in
            self?.soundEngine.playKeySound(.action)
            self?.showPanel(nil)
        }
        panelTitleLabel.font = UIFont.boldSystemFont(ofSize: 15.5)
        panelHideBtn.onTap = { [weak self] in
            self?.soundEngine.playKeySound(.action)
            self?.onHideKeyboardRequested?()
        }
        panelHeaderRow.addSubview(panelBackBtn)
        panelHeaderRow.addSubview(panelTitleLabel)
        panelHeaderRow.addSubview(panelHideBtn)
    }

    private func buildCandidateColumn() {
        pinyinPreviewLabel.font = UIFont.systemFont(ofSize: 12.5)
        candidateColumn.addSubview(pinyinPreviewLabel)

        candidateScroll.showsHorizontalScrollIndicator = false
        candidateScroll.bounces = false
        candidateStack.axis = .horizontal
        candidateStack.spacing = 4
        candidateStack.alignment = .center
        candidateStack.translatesAutoresizingMaskIntoConstraints = true
        candidateScroll.addSubview(candidateStack)

        hideCandidateBtn.setTitle("⌄", for: .normal)
        hideCandidateBtn.titleLabel?.font = UIFont.systemFont(ofSize: 18)
        hideCandidateBtn.addTarget(self, action: #selector(hideTapped), for: .touchUpInside)
        candidateColumn.addSubview(hideCandidateBtn)
    }

    @objc private func hideTapped() { onHideKeyboardRequested?() }

    // MARK: - Theme & Public API

    private func applyTheme() {
        backgroundColor = colors.background
        catOverlay.setDarkMode(isDarkMode)
        keyboardView.setTheme(colors)
        pinyinPreviewLabel.textColor = colors.pinyinText
        panelBackBtn.iconColor = colors.toolbarIcon
        panelHideBtn.iconColor = colors.toolbarIcon
        panelTitleLabel.textColor = colors.keyText
        for icon in toolbarIcons {
            icon.iconColor = colors.toolbarIcon
            icon.pillColor = nil
            icon.circleColor = isDarkMode ? UIColor(hex: "#2B2F38") : UIColor.white
        }
        panelBackBtn.circleColor = isDarkMode ? UIColor(hex: "#2B2F38") : UIColor.white
        panelHideBtn.circleColor = isDarkMode ? UIColor(hex: "#2B2F38") : UIColor.white
        if let active = activePanel { showPanel(active) }
        setNeedsLayout()
    }

    func refreshLocalization() {
        copy = AppStrings.current()
        keyboardView.setLocalizedCopy(copy)
        if let active = activePanel { showPanel(active) }
        setNeedsLayout()
    }

    private func syncKeyboardIconBadge() {
        kbBtn.isNineGridBadge = (keyboardView.getLayoutMode() == .pinyin9)
    }

    func applyLayoutMode(_ mode: KeyboardLayoutMode, persist: Bool = true) {
        keyboardView.setLayoutMode(mode)
        if persist {
            savedModeBeforeAutoEnglish = nil
            CatSkinStore.shared.layoutMode = mode
        }
        syncKeyboardIconBadge()
        if activePanel == "layouts" { showPanel("layouts") }
    }

    func setCatSkin(_ skin: CatSkin) {
        catOverlay.setSkin(skin)
        if activePanel == "cats" { showPanel("cats") }
    }

    func setPrivacyMode(_ enabled: Bool) {
        catOverlay.setPasswordMode(enabled)
    }

    func setFieldContext(preferAsciiEnglish: Bool) {
        if preferAsciiEnglish {
            if savedModeBeforeAutoEnglish == nil {
                savedModeBeforeAutoEnglish = CatSkinStore.shared.layoutMode
            }
            applyLayoutMode(.english26, persist: false)
        } else {
            if let prev = savedModeBeforeAutoEnglish {
                applyLayoutMode(prev, persist: false)
                savedModeBeforeAutoEnglish = nil
            } else {
                applyLayoutMode(CatSkinStore.shared.layoutMode, persist: false)
            }
        }
    }

    func updateCandidates(_ composingText: String, _ candidates: [Candidate]) {
        candidateStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        // Always update the preview label first: updateCandidateVisibility() keys off its text,
        // so an empty composition must clear the stale pinyin before toggling toolbar/candidate bars.
        pinyinPreviewLabel.text = composingText
        candidateWidths = []
        if composingText.isEmpty {
            updateCandidateVisibility()
            return
        }
        toolbarRow.isHidden = true
        panelHeaderRow.isHidden = true
        candidateColumn.isHidden = false

        for (idx, cand) in candidates.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(cand.text, for: .normal)
            btn.titleLabel?.font = UIFont.systemFont(ofSize: idx == 0 ? 18.5 : 17.5)
            btn.backgroundColor = idx == 0 ? colors.firstCandidateBg : .clear
            btn.setTitleColor(idx == 0 ? colors.firstCandidateText : colors.candidateText, for: .normal)
            btn.layer.cornerRadius = 8
            btn.tag = idx
            btn.addTarget(self, action: #selector(candidateTapped(_:)), for: .touchUpInside)
            let width = min(max(38, CGFloat(cand.text.count * 20) + 18), 132)
            candidateWidths.append(width)
            btn.widthAnchor.constraint(equalToConstant: width).isActive = true
            btn.heightAnchor.constraint(equalToConstant: 30).isActive = true
            candidateStack.addArrangedSubview(btn)
        }
        candidateScroll.contentOffset = .zero
        setNeedsLayout()
    }

    private var candidateWidths: [CGFloat] = []

    @objc private func candidateTapped(_ sender: UIButton) {
        let idx = candidateStack.arrangedSubviews.firstIndex(of: sender) ?? 0
        let all = candidateStack.arrangedSubviews.compactMap { $0 as? UIButton }
        guard idx < all.count, let text = all[idx].title(for: .normal) else { return }
        soundEngine.playKeySound(.action)
        let consumed = currentCandidatesCount(idx)
        onCandidateSelected?(Candidate(text: text, consumedLen: consumed, isEmoji: false))
    }

    private var lastCandidateLengths: [Int] = []
    func setCandidateLengths(_ lengths: [Int]) { lastCandidateLengths = lengths }
    private func currentCandidatesCount(_ idx: Int) -> Int {
        idx < lastCandidateLengths.count ? lastCandidateLengths[idx] : 0
    }

    private func updateCandidateVisibility() {
        let showCandidates = !(pinyinPreviewLabel.text ?? "").isEmpty
        candidateColumn.isHidden = !showCandidates
        toolbarRow.isHidden = showCandidates || activePanel != nil
        panelHeaderRow.isHidden = showCandidates || activePanel == nil
        // The cat lives in the header; hide it while the candidate strip or a panel owns
        // that strip so the mascot never sits on top of pinyin text.
        catOverlay.alpha = (showCandidates || activePanel != nil) ? 0 : 1
        setNeedsLayout()
    }

    func onHideCleanup() {
        keyboardView.cancelAllTouches()
        if activePanel != nil { showPanel(nil) }
    }

    func handleBackPressed() -> Bool {
        guard activePanel != nil else { return false }
        showPanel(nil)
        return true
    }

    // MARK: - Panels

    private func togglePanel(_ name: String) {
        if activePanel == name { showPanel(nil) } else { showPanel(name) }
    }

    private func showPanel(_ name: String?) {
        activePanel = name
        panelStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard let name = name else {
            keyboardView.isHidden = false
            panelScroll.isHidden = true
            updateCandidateVisibility()
            return
        }
        keyboardView.isHidden = true
        panelScroll.isHidden = false
        panelScroll.contentOffset = .zero
        candidateColumn.isHidden = true
        toolbarRow.isHidden = true
        panelHeaderRow.isHidden = false
        catOverlay.alpha = 0
        panelTitleLabel.text = ["layouts": copy.panelLayouts, "settings": copy.panelSettings,
                                "cats": copy.panelCats, "emoji": copy.panelEmoji][name] ?? ""

        switch name {
        case "layouts":
            let ordered: [KeyboardLayoutMode] = copy.lang == .en
                ? [.english26, .pinyin26, .pinyin9]
                : [.pinyin9, .pinyin26, .english26]
            for mode in ordered {
                let selected = (mode == keyboardView.getLayoutMode() && !keyboardView.isSymbols())
                panelStack.addArrangedSubview(makeLayoutCard(mode, selected: selected))
            }
        case "settings":
            let store = CatSkinStore.shared
            let tiles: [(String, String, Bool, () -> Void)] = [
                (copy.setSound, store.isSoundEnabled ? copy.stateOn : copy.stateMuted, store.isSoundEnabled, {
                    store.isSoundEnabled.toggle()
                    self.soundBtn?.isMuted = !store.isSoundEnabled
                }),
                (copy.setHaptic, store.isHapticEnabled ? copy.stateOn : copy.stateOff, store.isHapticEnabled, {
                    store.isHapticEnabled.toggle()
                }),
                (copy.setSystemClick, store.isSystemClickEnabled ? copy.stateOn : copy.stateOff, store.isSystemClickEnabled, {
                    store.isSystemClickEnabled.toggle()
                }),
                (copy.setPreedit, store.isNativePreeditEnabled ? copy.stateOn : copy.stateOff, store.isNativePreeditEnabled, {
                    store.isNativePreeditEnabled.toggle()
                }),
                (copy.setTheme, store.isDarkMode ? copy.stateDark : copy.stateLight, store.isDarkMode, {
                    store.isDarkMode.toggle()
                    self.applyTheme()
                }),
                (copy.setUiLang, AppStrings.uiLangLabel(store.uiLanguage), store.uiLanguage != .auto, {
                    store.uiLanguage = store.uiLanguage.next
                    self.refreshLocalization()
                }),
                (copy.setPrivacy, store.isPrivacyMode ? copy.stateOn : copy.stateOff, store.isPrivacyMode, {
                    store.isPrivacyMode.toggle()
                    self.catOverlay.setPasswordMode(store.isPrivacyMode)
                }),
                (copy.setOpenSettings, copy.step2Title, false, {
                    self.onOpenSettingsRequested?()
                })
            ]
            addChunkedTiles(tiles, columns: 2)
        case "cats":
            let current = catOverlay.getSkin()
            let cards = CatSkin.allCases.map { skin in makeCatCard(skin, selected: skin == current) }
            addChunkedViews(cards, columns: 2)
        case "emoji":
            let emojiViews = AppStrings.emojis.map { e in makePanelCell(e, size: 22) {
                self.soundEngine.playKeySound(.letter)
                self.onDirectTextInsert?(e)
            } }
            addChunkedViews(emojiViews, columns: 8)
            let phraseViews = copy.quickPhrases.map { p in makePanelCell(p, size: 12.5) {
                self.soundEngine.playKeySound(.letter)
                self.onDirectTextInsert?(p)
            } }
            addChunkedViews(phraseViews, columns: 2)
        default: break
        }
        setNeedsLayout()
    }

    private func addChunkedViews(_ views: [UIView], columns: Int) {
        var index = 0
        while index < views.count {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 6
            row.distribution = .fillEqually
            for _ in 0..<columns {
                if index < views.count {
                    row.addArrangedSubview(views[index])
                    index += 1
                } else {
                    row.addArrangedSubview(UIView())
                }
            }
            panelStack.addArrangedSubview(row)
        }
    }

    private func addChunkedTiles(_ tiles: [(String, String, Bool, () -> Void)], columns: Int) {
        var index = 0
        while index < tiles.count {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 6
            row.distribution = .fillEqually
            for _ in 0..<columns {
                if index < tiles.count {
                    let t = tiles[index]
                    row.addArrangedSubview(makeSettingTile(t.0, t.1, t.2, t.3))
                    index += 1
                } else {
                    row.addArrangedSubview(UIView())
                }
            }
            panelStack.addArrangedSubview(row)
        }
    }

    private func makeLayoutCard(_ mode: KeyboardLayoutMode, selected: Bool) -> UIView {
        let card = UIButton(type: .custom)
        card.backgroundColor = colors.keyBg
        card.layer.cornerRadius = 12
        card.layer.borderWidth = selected ? 2 : 1
        card.layer.borderColor = (selected ? colors.actionKeyBg : colors.keyShadow).cgColor
        let title = UILabel()
        title.text = AppStrings.layoutTitle(mode, copy.lang)
        title.font = UIFont.boldSystemFont(ofSize: 15)
        title.textColor = selected ? colors.actionKeyBg : colors.keyText
        let subtitle = UILabel()
        subtitle.text = AppStrings.layoutSubtitle(mode, copy.lang)
        subtitle.font = UIFont.systemFont(ofSize: 11.5)
        subtitle.textColor = colors.pinyinText
        let badge = UILabel()
        badge.text = selected ? copy.badgeCurrent : copy.badgeSwitch
        badge.font = UIFont.boldSystemFont(ofSize: 12.5)
        badge.textColor = selected ? .white : colors.keyText
        badge.backgroundColor = selected ? colors.actionKeyBg : colors.background
        badge.layer.cornerRadius = 14
        badge.textAlignment = .center
        let col = UIStackView(arrangedSubviews: [title, subtitle])
        col.axis = .vertical
        col.spacing = 2
        let row = UIStackView(arrangedSubviews: [col, badge])
        row.axis = .horizontal
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        row.isUserInteractionEnabled = false
        card.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            row.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            card.heightAnchor.constraint(equalToConstant: 62)
        ])
        card.addTarget(self, action: #selector(layoutCardTapped(_:)), for: .touchUpInside)
        card.tag = KeyboardLayoutMode.allCases.firstIndex(of: mode) ?? 0
        return card
    }

    @objc private func layoutCardTapped(_ sender: UIButton) {
        let mode = KeyboardLayoutMode.allCases[sender.tag]
        soundEngine.playKeySound(.action)
        applyLayoutMode(mode, persist: true)
        onLayoutModeChanged?(mode)
        showPanel(nil)
    }

    private func makeSettingTile(_ title: String, _ status: String, _ active: Bool,
                                 _ action: @escaping () -> Void) -> UIView {
        let btn = UIButton(type: .custom)
        btn.backgroundColor = colors.keyBg
        btn.layer.cornerRadius = 11
        btn.layer.borderWidth = active ? 1.6 : 1
        btn.layer.borderColor = (active ? colors.actionKeyBg : colors.keyShadow).cgColor
        let t = UILabel()
        t.text = title
        t.font = UIFont.boldSystemFont(ofSize: 13.5)
        t.textColor = colors.keyText
        let s = UILabel()
        s.text = status
        s.font = UIFont.systemFont(ofSize: 11.5)
        s.textColor = active ? colors.actionKeyBg : colors.pinyinText
        let stack = UIStackView(arrangedSubviews: [t, s])
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.isUserInteractionEnabled = false
        btn.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: btn.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: btn.trailingAnchor, constant: -12),
            stack.centerYAnchor.constraint(equalTo: btn.centerYAnchor),
            btn.heightAnchor.constraint(equalToConstant: 60)
        ])
        btn.onTap = { [weak self] in
            self?.soundEngine.playKeySound(.action)
            action()
            self?.showPanel("settings")
        }
        return btn
    }

    private func makeCatCard(_ skin: CatSkin, selected: Bool) -> UIView {
        let btn = UIButton(type: .custom)
        btn.backgroundColor = colors.keyBg
        btn.layer.cornerRadius = 12
        btn.layer.borderWidth = selected ? 2 : 1
        btn.layer.borderColor = (selected ? colors.actionKeyBg : colors.keyShadow).cgColor
        let preview = MiniCatPreviewView(skin: skin, isDarkMode: isDarkMode)
        preview.translatesAutoresizingMaskIntoConstraints = false
        let name = UILabel()
        name.text = AppStrings.catName(skin, copy.lang) + (selected ? " ✓" : "")
        name.font = UIFont.boldSystemFont(ofSize: 14.5)
        name.textColor = selected ? colors.actionKeyBg : colors.keyText
        let tag = UILabel()
        tag.text = AppStrings.catTag(skin, copy.lang)
        tag.font = UIFont.systemFont(ofSize: 11.5)
        tag.textColor = colors.pinyinText
        let col = UIStackView(arrangedSubviews: [name, tag])
        col.axis = .vertical
        col.spacing = 2
        let row = UIStackView(arrangedSubviews: [preview, col])
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        row.isUserInteractionEnabled = false
        btn.addSubview(row)
        NSLayoutConstraint.activate([
            preview.widthAnchor.constraint(equalToConstant: 52),
            preview.heightAnchor.constraint(equalToConstant: 56),
            row.leadingAnchor.constraint(equalTo: btn.leadingAnchor, constant: 10),
            row.trailingAnchor.constraint(equalTo: btn.trailingAnchor, constant: -10),
            row.centerYAnchor.constraint(equalTo: btn.centerYAnchor),
            btn.heightAnchor.constraint(equalToConstant: 84)
        ])
        btn.onTap = { [weak self] in
            self?.soundEngine.playKeySound(.action)
            CatSkinStore.shared.skin = skin
            self?.setCatSkin(skin)
            self?.showPanel(nil)
        }
        return btn
    }

    private func makePanelCell(_ text: String, size: CGFloat, _ action: @escaping () -> Void) -> UIView {
        let btn = UIButton(type: .custom)
        btn.setTitle(text, for: .normal)
        btn.titleLabel?.font = UIFont.systemFont(ofSize: size)
        btn.setTitleColor(colors.keyText, for: .normal)
        btn.backgroundColor = colors.keyBg
        btn.layer.cornerRadius = 8
        btn.heightAnchor.constraint(equalToConstant: 40).isActive = true
        btn.onTap = action
        return btn
    }
}

// MARK: - Small Helpers

private extension UIButton {
    private struct Assoc {
        static var tap: UInt8 = 0
    }
    var onTap: (() -> Void)? {
        get { objc_getAssociatedObject(self, &Assoc.tap) as? (() -> Void) }
        set {
            objc_setAssociatedObject(self, &Assoc.tap, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            if newValue != nil {
                removeTarget(self, action: #selector(fireOnTap), for: .touchUpInside)
                addTarget(self, action: #selector(fireOnTap), for: .touchUpInside)
            }
        }
    }
    @objc private func fireOnTap() { onTap?() }
}
