import UIKit

/// Root input view that advertises the standard system keyboard click (UIInputViewAudioFeedback).
final class CatInputView: UIView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}

/// UIInputViewController port of CatInputMethodService.kt on the
/// quanpin-keyboard layout architecture:
/// - fixed height constraint (302pt, clamped 260-360), priority 999
///   + hard cap — the proven pattern for iOS 26's bottom system dock;
/// - 54pt top bar (toolbar / candidate modes) + stack-based key area;
/// - the maobao feature layer (vector cats, double-paw strikes, offline
///   pinyin engine, WAV sounds, sweat / combo / paw prints) rides a
///   single key-press hook.
/// All typing data stays local: no network, no analytics, no keyboard logging.
final class KeyboardViewController: UIInputViewController {

    private enum PanelKind {
        case letters, nine, numbers, symbols, emoji, settings, layouts, cats, clipboard
    }

    /// What the top-bar candidate strip currently shows.
    private enum BarMode {
        case none, pinyin, punctuation, expression
    }

    private let soundEngine = CatSoundEngine()
    private let pinyinEngine = OfflinePinyinEngine()

    // Layout (quanpin pattern)
    private var heightConstraint: NSLayoutConstraint!
    private var maxHeightConstraint: NSLayoutConstraint!
    /// contentArea's top pin — must be re-created whenever the top
    /// bar instance is replaced (rebuildTopBar), otherwise removing
    /// the old bar destroys the anchor and the key area collapses.
    private var contentAreaTopConstraint: NSLayoutConstraint!
    private var topBar = QKTopBar()
    private let contentArea = UIView()
    private var catOverlay: CatOverlayView!

    // Panels
    private var lettersPanel: UIView?
    private var ninePanel: UIView?
    private var symbolsPanel: UIView?
    private var emojiPanel: UIView?
    private var settingsPanel: UIView?
    private var layoutsPanel: UIView?
    private var catsPanel: UIView?
    private var activePanel: PanelKind = .letters
    private var lettersUppercase = false
    /// Where the symbol page was opened from (numbers panel's 「符」
    /// returns to numbers; nine-grid's returns to nine).
    private var symbolsSource: PanelKind = .letters

    // Weak key refs for label refreshes
    private weak var lettersActionKey: QKKeyButton?
    private weak var lettersShiftKey: QKKeyButton?
    private weak var lettersLangKey: QKKeyButton?

    // Composition state (1:1 port of CatInputMethodService.kt)
    private var composingBuffer = ""
    private var pinnedT9Syllable: String? = nil
    private var currentCandidates: [Candidate] = []
    private var defaultActionLabel = "Send"
    private var barMode: BarMode = .none
    private var punctSymbols: [String] = []
    /// Number-pad expression, shown in the candidate bar.
    private var exprBuffer = ""
    /// Cumulative pan translation for cursor stepping.
    private var cursorPanAccumulator: CGFloat = 0
    /// Deleted characters from the delete-key left-slide gesture,
    /// restored one per right-slide step.
    private var deletedUndoStack: [String] = []

    private var isPrivacyField: Bool { CatSkinStore.shared.isPrivacyMode }

    private var markedTextDisplay = ""
    private var isMutatingHostText = false
    private var lastOwnProxyMutationMs: Double = 0

    private let t9PunctCycle = ["，", "。", "？", "！", "@", "."]
    private var t9PunctIndex = 0
    private var lastT9PunctTapMs: Double = 0
    private var lastEnglishSpaceMs: Double = 0

    private var nowMs: Double { Date().timeIntervalSince1970 * 1000.0 }

    private var shouldUseNativePreedit: Bool {
        CatSkinStore.shared.isNativePreeditEnabled && !isPrivacyField
    }

    private var colors: CatKeyboardColors {
        CatSkinStore.shared.isDarkMode
            ? CatKeyboardThemes.dark : CatKeyboardThemes.light
    }

    override func loadView() {
        view = CatInputView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let store = CatSkinStore.shared
        view.backgroundColor = colors.background

        // Height: quanpin pattern — fixed constraint at the user
        // height (260-360, default 302), priority 999, plus a hard
        // required cap so no panel can stretch the keyboard.
        let saved = CatSkinStore.shared.keyboardHeight
        let clamped: CGFloat = saved > 0
            ? CGFloat(saved) : 302
        heightConstraint = view.heightAnchor.constraint(equalToConstant: clamped)
        heightConstraint.priority = UILayoutPriority(999)
        heightConstraint.isActive = true
        maxHeightConstraint = view.heightAnchor.constraint(
            lessThanOrEqualToConstant: clamped)
        maxHeightConstraint.priority = .required
        maxHeightConstraint.isActive = true

        topBar.translatesAutoresizingMaskIntoConstraints = false
        topBar.delegate = self
        view.addSubview(topBar)

        contentArea.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(contentArea)

        catOverlay = CatOverlayView(frame: view.bounds)
        catOverlay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(catOverlay)

        contentAreaTopConstraint =
            contentArea.topAnchor.constraint(equalTo: topBar.bottomAnchor)
        NSLayoutConstraint.activate([
            topBar.topAnchor.constraint(equalTo: view.topAnchor),
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topBar.heightAnchor.constraint(equalToConstant: 54),

            contentAreaTopConstraint,
            contentArea.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentArea.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentArea.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            catOverlay.topAnchor.constraint(equalTo: view.topAnchor),
            catOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            catOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            catOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        // One key-press hook drives sound, haptics and the cat
        // (double-paw strikes, sweat, combo, paw prints).
        QKKeyButton.onAnyKeyPress = { [weak self] key in
            guard let self, self.view.window != nil else { return }
            if key.feedback == .letter, key.soundRow > 0 {
                self.soundEngine.playTapSound(row: key.soundRow)
            } else {
                self.soundEngine.playKeySound(key.feedback)
            }
            self.soundEngine.playHaptic(key.feedback)
            let frame = key.convert(key.bounds, to: self.view)
            self.catOverlay.onKeyStrike(
                keyX: Float(frame.midX), keyY: Float(frame.midY),
                type: key.feedback)
            // New delete press resets the slide-restore stack.
            if key.isDeleteRepeat {
                self.deletedUndoStack.removeAll()
            }
        }

        // Slide anywhere (except the delete keys) moves the cursor:
        // quanpin parity. cancelsTouchesInView = false keeps key
        // taps working while the pan tracks.
        let pan = UIPanGestureRecognizer(
            target: self, action: #selector(cursorPanned(_:)))
        pan.cancelsTouchesInView = false
        pan.delegate = self
        view.addGestureRecognizer(pan)

        catOverlay.setSkin(store.skin)
        catOverlay.setDarkMode(store.isDarkMode)
        catOverlay.setPasswordMode(store.isPrivacyMode)
        catOverlay.setHeaderHeight(56)
        catOverlay.onComboMilestone = { [weak self] in
            self?.soundEngine.playPurr()
        }

        showPanel(.letters)
        refreshActionLabel()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.pinyinEngine.ensureLoaded()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        resetComposing()
        captureClipboardSnapshot()
        catOverlay.setSkin(CatSkinStore.shared.skin)
        catOverlay.setDarkMode(CatSkinStore.shared.isDarkMode)
        catOverlay.setPasswordMode(CatSkinStore.shared.isPrivacyMode)
        catOverlay.onWindowVisibilityChanged(visible: true)
        rebuildPanels()
        refreshActionLabel()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        catOverlay.onWindowVisibilityChanged(visible: false)
        resetComposing()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let bounds = view.bounds
        guard bounds.height > 80 else { return }
        let sceneLandscape = view.window?.windowScene?.interfaceOrientation.isLandscape
        let landscape = sceneLandscape ?? (bounds.width > bounds.height)
        catOverlay.setCatScale(landscape ? 0.80 : 0.92)
        // Cat sits in the free slot between the left icon cluster
        // (ends at 4 + 4*40 = 164) and the right cluster (starts at
        // w - 84), so it never covers the sound / hide icons.
        catOverlay.setCatCenterX((bounds.width + 80) / 2)
        let desired = clampedKeyboardHeight
        if abs(preferredContentSize.height - desired) > 0.5 ||
            abs(preferredContentSize.width - bounds.width) > 0.5 {
            preferredContentSize = CGSize(width: bounds.width, height: desired)
        }
    }

    private var clampedKeyboardHeight: CGFloat { CGFloat(min(max(302, 260), 360)) }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        guard !composingBuffer.isEmpty else { return }
        if isMutatingHostText || nowMs - lastOwnProxyMutationMs < 250 { return }
        if !markedTextDisplay.isEmpty {
            let context = textDocumentProxy.documentContextBeforeInput ?? ""
            if context.hasSuffix(markedTextDisplay) { return }
        }
        resetComposing()
    }

    @objc private func openAppSettings() {
        // Keyboard extensions cannot launch the host App or Settings URLs.
        commitComposingIfNeeded()
        insertTextRespectingMarked(CatSkinStore.shared.effectiveCopyLanguage == .zh
            ? "设置 → 通用 → 键盘 → 猫咪输入法 → 允许完全访问"
            : "Settings → General → Keyboard → Cat Keyboard → Allow Full Access")
    }

    // MARK: - Panel switching

    private func showPanel(_ kind: PanelKind) {
        if kind == .symbols {
            symbolsSource = activePanel
        }
        activePanel = kind
        contentArea.subviews.forEach { $0.removeFromSuperview() }
        let panel: UIView
        switch kind {
        case .letters:
            panel = buildLettersPanel()
            lettersPanel = panel
        case .nine:
            panel = buildNinePanel()
            ninePanel = panel
        case .numbers:
            panel = buildNumbersPanel()
        case .symbols:
            if symbolsPanel == nil { symbolsPanel = buildSymbolsPanel() }
            panel = symbolsPanel!
        case .emoji:
            if emojiPanel == nil { emojiPanel = buildEmojiPanel() }
            panel = emojiPanel!
        case .settings:
            panel = buildSettingsPanel()
            settingsPanel = panel
        case .layouts:
            if layoutsPanel == nil { layoutsPanel = buildLayoutsPanel() }
            panel = layoutsPanel!
        case .cats:
            if catsPanel == nil { catsPanel = buildCatsPanel() }
            panel = catsPanel!
        case .clipboard:
            panel = buildClipboardPanel()
        }
        panel.translatesAutoresizingMaskIntoConstraints = false
        contentArea.addSubview(panel)
        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: contentArea.topAnchor),
            panel.bottomAnchor.constraint(equalTo: contentArea.bottomAnchor),
            panel.leadingAnchor.constraint(equalTo: contentArea.leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: contentArea.trailingAnchor)
        ])
    }

    /// Drops cached side panels so theme / language changes re-render.
    private func rebuildPanels() {
        symbolsPanel = nil
        emojiPanel = nil
        settingsPanel = nil
        layoutsPanel = nil
        catsPanel = nil
        lettersPanel = nil
        ninePanel = nil
        showPanel(activePanel == .nine ? .nine : activePanel)
    }

    private func buildLettersPanel() -> UIView {
        let store = CatSkinStore.shared
        let mode = store.layoutMode
        let copy = AppStrings.current()
        return QKPanels.letters26(
            mode: mode, uppercase: lettersUppercase,
            colors: colors, copy: copy,
            actionLabel: composingBuffer.isEmpty ? defaultActionLabel : copy.keyConfirm,
            onActionKeyBuilt: { [weak self] key in self?.lettersActionKey = key },
            onTap: { [weak self] ch in self?.handleChar(ch) },
            onShift: { [weak self] in
                guard let self else { return }
                self.lettersUppercase.toggle()
                self.rebuildLettersPanelOnly()
            },
            onDelete: { [weak self] in self?.handleBackspace() },
            onSwipeDeleteLeft: { [weak self] in self?.deleteSlideStep() },
            onSwipeDeleteRestore: { [weak self] in self?.restoreSlideStep() },
            onNumbers: { [weak self] in self?.enterNumbersPanel() },
            onComma: { [weak self] in self?.handleComma() },
            onHoldComma: { [weak self] in self?.showPunctuationBar() },
            onPeriod: { [weak self] in self?.handlePeriod() },
            onSpace: { [weak self] in self?.handleSpace() },
            onLangToggle: { [weak self] in self?.handleLangToggle() },
            onAction: { [weak self] in self?.handleAction() },
            onDirectInsert: { [weak self] text in self?.handleDirectInsert(text) }
        )
    }

    /// Rebuild just the letters panel in place (shift toggle).
    private func rebuildLettersPanelOnly() {
        guard activePanel == .letters, let old = lettersPanel else { return }
        let fresh = buildLettersPanel()
        fresh.translatesAutoresizingMaskIntoConstraints = false
        contentArea.addSubview(fresh)
        NSLayoutConstraint.activate([
            fresh.topAnchor.constraint(equalTo: contentArea.topAnchor),
            fresh.bottomAnchor.constraint(equalTo: contentArea.bottomAnchor),
            fresh.leadingAnchor.constraint(equalTo: contentArea.leadingAnchor),
            fresh.trailingAnchor.constraint(equalTo: contentArea.trailingAnchor)
        ])
        old.removeFromSuperview()
        lettersPanel = fresh
    }

    private func buildNinePanel() -> UIView {
        return QKPanels.nineGrid(
            colors: colors,
            onTapDigit: { [weak self] digit in self?.handleT9Digit(digit) },
            onDelete: { [weak self] in self?.handleBackspace() },
            onSymbols: { [weak self] in self?.showPanel(.symbols) },
            onComma: { [weak self] in self?.handleComma() },
            onHoldComma: { [weak self] in self?.showPunctuationBar() },
            onPeriod: { [weak self] in self?.handlePeriod() },
            onSpace: { [weak self] in self?.handleSpace() },
            onLangToggle: { [weak self] in self?.handleLangToggle() },
            onAction: { [weak self] in self?.handleAction() }
        )
    }

    private func buildSymbolsPanel() -> UIView {
        QKPanels.symbolsPanel(
            colors: colors,
            onTapSymbol: { [weak self] symbol in
                guard let self else { return }
                self.commitComposingIfNeeded()
                self.insertTextRespectingMarked(symbol)
            },
            onBack: { [weak self] in
                guard let self else { return }
                switch self.symbolsSource {
                case .numbers: self.showPanel(.numbers)
                case .nine: self.showPanel(.nine)
                default: self.showPanel(.letters)
                }
            })
    }

    private func loadEmojiList() -> [String] {
        guard let url = Bundle.main.url(forResource: "emoji_pinyin",
                                        withExtension: "tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { return [] }
        var seen = Set<String>()
        var out: [String] = []
        for line in text.split(separator: "\n") {
            let cols = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard cols.count >= 2 else { continue }
            for emoji in cols[1].split(separator: ",") {
                let e = String(emoji)
                if seen.insert(e).inserted { out.append(e) }
            }
        }
        return out
    }

    private func buildEmojiPanel() -> UIView {
        QKPanels.emojiPanel(
            emojis: loadEmojiList(),
            colors: colors,
            onTapEmoji: { [weak self] emoji in
                guard let self else { return }
                self.commitComposingIfNeeded()
                self.insertTextRespectingMarked(emoji)
            },
            onBack: { [weak self] in
                guard let self else { return }
                self.showPanel(CatSkinStore.shared.layoutMode == .pinyin9 ? .nine : .letters)
            })
    }

    private func buildSettingsPanel() -> UIView {
        QKSidePanels.settingsPanel(
            colors: colors, dark: CatSkinStore.shared.isDarkMode,
            copy: AppStrings.current(),
            onTapTile: { [weak self] id in self?.handleSettingTile(id) },
            onSwitch: { [weak self] id, on in self?.handleSettingSwitch(id, on) },
            onHeightChange: { [weak self] value in self?.applyKeyboardHeight(value) },
            onHapticChange: { [weak self] value in
                CatSkinStore.shared.hapticIntensity = value
                _ = self
            })
    }

    /// quanpin parity: live keyboard-height application from the
    /// settings slider (260-360 band enforced by the store).
    private func applyKeyboardHeight(_ value: Double) {
        CatSkinStore.shared.keyboardHeight = value
        let clamped: CGFloat = value > 0 ? CGFloat(value) : 302
        heightConstraint?.constant = clamped
        maxHeightConstraint?.constant = clamped
        if abs(preferredContentSize.height - clamped) > 0.5 {
            preferredContentSize = CGSize(width: view.bounds.width,
                                          height: clamped)
        }
    }

    /// Snapshot the pasteboard head into the history (quanpin parity:
    /// 剪贴板历史，点条目上屏). Without Full Access the read silently
    /// returns nil, so the history simply stays empty.
    private func captureClipboardSnapshot() {
        guard let text = UIPasteboard.general.string,
              !text.isEmpty else { return }
        var history = CatSkinStore.shared.clipboardHistory
        if history.first != text {
            history.removeAll { $0 == text }
            history.insert(text, at: 0)
            CatSkinStore.shared.clipboardHistory = history
        }
    }

    private func buildNumbersPanel() -> UIView {
        QKPanels.numbersPanel(
            colors: colors,
            onExprKey: { [weak self] ch in self?.handleExprKey(ch) },
            onEquals: { [weak self] in self?.handleExprEquals() },
            onDelete: { [weak self] in self?.handleBackspace() },
            onSymbols: { [weak self] in self?.showPanel(.symbols) },
            onBack: { [weak self] in self?.leaveNumbersPanel() },
            onAction: { [weak self] in self?.handleExprCommitAndLeave() })
    }

    private func buildClipboardPanel() -> UIView {
        let entries = CatSkinStore.shared.clipboardHistory
        return QKPanels.clipboardPanel(
            colors: colors, dark: CatSkinStore.shared.isDarkMode,
            entries: entries,
            onTapEntry: { [weak self] idx in
                guard let self else { return }
                guard idx < entries.count else { return }
                self.insertTextRespectingMarked(entries[idx])
                self.showPanel(self.activeTypingPanel())
            },
            onClear: { [weak self] in
                CatSkinStore.shared.clipboardHistory = []
                self?.showPanel(.clipboard)
            },
            onBack: { [weak self] in
                guard let self else { return }
                self.showPanel(self.activeTypingPanel())
            })
    }

    // MARK: - Numbers panel (math)

    private func enterNumbersPanel() {
        commitComposingIfNeeded()
        exprBuffer = ""
        showPanel(.numbers)
        topBar.showToolbar()
    }

    private func leaveNumbersPanel() {
        commitExprIfNeeded()
        showPanel(activeTypingPanel())
    }

    private func handleExprCommitAndLeave() {
        commitExprIfNeeded()
        showPanel(activeTypingPanel())
    }

    private func handleExprKey(_ ch: String) {
        exprBuffer += ch
        refreshExprCandidates()
    }

    private func handleExprEquals() {
        guard !exprBuffer.isEmpty else { return }
        let result = ExprEvaluator.evaluate(exprBuffer).map { ExprEvaluator.format($0) }
        let text = result.map { "\(exprBuffer)=\($0)" } ?? exprBuffer
        insertTextRespectingMarked(text)
        clearMarkedText()
        exprBuffer = ""
        showPanel(activeTypingPanel())
    }

    /// Commit the current expression (or its result) into the host
    /// field; used when leaving the numbers panel via 返回 / 发送.
    private func commitExprIfNeeded() {
        guard !exprBuffer.isEmpty else {
            clearMarkedText()
            return
        }
        let result = ExprEvaluator.evaluate(exprBuffer).map { ExprEvaluator.format($0) }
        let text = result.map { "\(exprBuffer)=\($0)" } ?? exprBuffer
        commitText(text)
        exprBuffer = ""
    }

    private func refreshExprCandidates() {
        guard !exprBuffer.isEmpty else {
            topBar.showToolbar()
            return
        }
        barMode = .expression
        var items: [QKCandidateView.Item] = []
        if let value = ExprEvaluator.evaluate(exprBuffer), value.isFinite {
            let result = ExprEvaluator.format(value)
            items = [.init(text: "\(exprBuffer)=\(result)", isEmoji: false),
                     .init(text: result, isEmoji: false)]
        } else {
            items = [.init(text: exprBuffer, isEmoji: false)]
        }
        topBar.showCandidates(exprBuffer, items)
        syncMarkedText(exprBuffer)
    }

    // MARK: - Punctuation bar (long-press comma, quanpin parity)

    private func showPunctuationBar() {
        punctSymbols = ["，", "。", "？", "！", "…", "、", "：", "；",
                        "～", "《", "》", "“", "”", "@", "#", "%"]
        barMode = .punctuation
        let items = punctSymbols.map {
            QKCandidateView.Item(text: $0, isEmoji: false)
        }
        topBar.showCandidates("标点", items)
    }

    /// Swipe-up / direct insert path: commit any composition, then
    /// insert the character as-is (uppercase preserved).
    private func handleDirectInsert(_ text: String) {
        commitComposingIfNeeded()
        insertTextRespectingMarked(text)
    }

    private func buildLayoutsPanel() -> UIView {
        QKSidePanels.layoutsPanel(
            colors: colors, dark: CatSkinStore.shared.isDarkMode,
            copy: AppStrings.current(),
            current: CatSkinStore.shared.layoutMode,
            onTapLayout: { [weak self] mode in
                guard let self else { return }
                CatSkinStore.shared.layoutMode = mode
                self.commitComposingIfNeeded()
                self.rebuildPanels()
                self.showPanel(mode == .pinyin9 ? .nine : .letters)
            })
    }

    private func buildCatsPanel() -> UIView {
        QKSidePanels.catsPanel(
            colors: colors, dark: CatSkinStore.shared.isDarkMode,
            copy: AppStrings.current(),
            current: CatSkinStore.shared.skin,
            onTapCat: { [weak self] skin in
                guard let self else { return }
                CatSkinStore.shared.skin = skin
                self.catOverlay.setSkin(skin)
                self.rebuildPanels()
            })
    }

    /// Switch rows write values directly; the panel stays alive so
    /// the UISwitch state and the store never fight.
    private func handleSettingSwitch(_ id: String, _ on: Bool) {
        let store = CatSkinStore.shared
        switch id {
        case "sound":
            store.isSoundEnabled = on
            topBar.syncSoundIcon()
        case "haptic": store.isHapticEnabled = on
        case "theme":
            store.isDarkMode = on
            applyTheme()
        case "privacy":
            store.isPrivacyMode = on
            catOverlay.setPasswordMode(on)
        case "preedit": store.isNativePreeditEnabled = on
        case "systemClick": store.isSystemClickEnabled = on
        default: break
        }
    }

    private func handleSettingTile(_ id: String) {
        let store = CatSkinStore.shared
        if id == "clipboard" {
            commitComposingIfNeeded()
            showPanel(.clipboard)
            return
        }
        switch id {
        case "uiLang": store.uiLanguage = store.uiLanguage.next
        case "layout":
            let all = KeyboardLayoutMode.allCases
            let idx = all.firstIndex(of: store.layoutMode) ?? 0
            let next = all[(idx + 1) % all.count]
            store.layoutMode = next
            commitComposingIfNeeded()
            rebuildPanels()
            showPanel(next == .pinyin9 ? .nine : .letters)
            return
        case "soundPack":
            store.catSoundPack = store.catSoundPack == "bright" ? "standard" : "bright"
            soundEngine.reloadRowSounds()
        case "openSettings": openAppSettings()
        default: break
        }
        settingsPanel = nil
        showPanel(.settings)
    }

    private func applyTheme() {
        view.backgroundColor = colors.background
        catOverlay.setDarkMode(CatSkinStore.shared.isDarkMode)
        rebuildTopBar()
        rebuildPanels()
    }

    private func rebuildTopBar() {
        topBar.removeFromSuperview()
        let fresh = QKTopBar()
        fresh.delegate = self
        fresh.translatesAutoresizingMaskIntoConstraints = false
        topBar = fresh
        view.addSubview(topBar)
        view.bringSubviewToFront(catOverlay)
        contentAreaTopConstraint.isActive = false
        contentAreaTopConstraint =
            contentArea.topAnchor.constraint(equalTo: topBar.bottomAnchor)
        contentAreaTopConstraint.isActive = true
        NSLayoutConstraint.activate([
            topBar.topAnchor.constraint(equalTo: view.topAnchor),
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topBar.heightAnchor.constraint(equalToConstant: 54)
        ])
        if composingBuffer.isEmpty {
            topBar.showToolbar()
        } else {
            refreshCandidates()
        }
    }

    // MARK: - Key handling (port of handleKey)

    private func handleChar(_ ch: String) {
        let mode = CatSkinStore.shared.layoutMode
        let isAsciiLetter = ch.count == 1 && ch.lowercased().first.map {
            ("a"..."z").contains($0)
        } ?? false
        if mode == .pinyin26 && activePanel == .letters && isAsciiLetter {
            composingBuffer += ch.lowercased()
            refreshCandidates()
        } else {
            commitComposingIfNeeded()
            insertTextRespectingMarked(lettersUppercase ? ch : ch.lowercased())
            if lettersUppercase && mode == .english26 {
                lettersUppercase = false
                rebuildLettersPanelOnly()
            }
        }
    }

    private func handleT9Digit(_ digit: String) {
        guard digit.count == 1, ("2"..."9").contains(digit.first!) else { return }
        composingBuffer += digit
        pinnedT9Syllable = nil
        refreshCandidates()
    }

    // MARK: - Delete slide gestures (quanpin parity)

    /// Left-slide step: drop the grapheme before the caret onto the
    /// undo stack. Uses the same cluster-aware deletion as the tap.
    private func deleteSlideStep() {
        guard let before = textDocumentProxy.documentContextBeforeInput,
              !before.isEmpty else { return }
        let last = String(before.suffix(1))
        deletedUndoStack.append(last)
        deleteOneGraphemeBeforeCursor()
    }

    /// Right-slide step: re-insert the most recently slide-deleted
    /// character.
    private func restoreSlideStep() {
        guard let ch = deletedUndoStack.popLast() else { return }
        textDocumentProxy.insertText(ch)
    }

    private func handleComma() {
        commitComposingIfNeeded()
        let isChinese = CatSkinStore.shared.layoutMode.isChinese
        insertTextRespectingMarked(isChinese ? "，" : ",")
    }

    private func handlePeriod() {
        commitComposingIfNeeded()
        let isChinese = CatSkinStore.shared.layoutMode.isChinese
        insertTextRespectingMarked(isChinese ? "。" : ".")
    }

    private func handleBackspace() {
        if activePanel == .numbers && !exprBuffer.isEmpty {
            exprBuffer.removeLast()
            refreshExprCandidates()
            return
        }
        if !composingBuffer.isEmpty {
            composingBuffer.removeLast()
            pinnedT9Syllable = nil
            refreshCandidates()
        } else {
            deleteOneGraphemeBeforeCursor()
        }
    }

    private func handleSpace() {
        let proxy = textDocumentProxy
        let mode = CatSkinStore.shared.layoutMode
        if !composingBuffer.isEmpty {
            if let first = currentCandidates.first {
                commitCandidate(first)
            } else {
                commitText(composingBuffer)
                clearComposingInternal()
                insertTextRespectingMarked(" ")
            }
        } else if mode == .english26 {
            let now = nowMs
            let before = proxy.documentContextBeforeInput ?? ""
            let prevChar = before.dropLast().last
            let isLetterOrDigit = prevChar?.isLetter == true || prevChar?.isNumber == true
            if now - lastEnglishSpaceMs < 420 && before.count >= 2 &&
                before.hasSuffix(" ") && isLetterOrDigit {
                withProxyMutation { proxy.deleteBackward() }
                insertTextRespectingMarked(". ")
                lastEnglishSpaceMs = 0
            } else {
                insertTextRespectingMarked(" ")
                lastEnglishSpaceMs = now
            }
        } else {
            insertTextRespectingMarked(" ")
        }
    }

    private func handleLangToggle() {
        commitComposingIfNeeded()
        let store = CatSkinStore.shared
        let mode = store.layoutMode
        let next: KeyboardLayoutMode = mode.isChinese
            ? .english26 : store.preferredChineseLayout
        store.layoutMode = next
        lettersUppercase = false
        rebuildPanels()
        showPanel(next == .pinyin9 ? .nine : .letters)
    }

    private func handleAction() {
        if !composingBuffer.isEmpty {
            if let first = currentCandidates.first {
                commitCandidate(first)
            } else {
                commitText(composingBuffer)
                clearComposingInternal()
            }
        } else {
            insertTextRespectingMarked("\n")
        }
    }

    /// Best-effort grapheme-cluster deletion (ZWJ / emoji / flags).
    private func deleteOneGraphemeBeforeCursor() {
        let proxy = textDocumentProxy
        guard let before = proxy.documentContextBeforeInput, !before.isEmpty else {
            withProxyMutation { proxy.deleteBackward() }
            return
        }
        let chars = Array(before)
        var idx = chars.count
        var deleteCount = 0

        func stepBackCodePoint() -> Int? {
            guard idx > 0 else { return nil }
            let ch = chars[idx - 1]
            idx -= 1
            deleteCount += 1
            return ch.unicodeScalars.first.map { Int($0.value) }
        }

        var cp = stepBackCodePoint()
        if cp == 0x20E3 {
            cp = stepBackCodePoint()
            if cp == 0xFE0F { _ = stepBackCodePoint() }
        } else {
            while let c = cp, c == 0xFE0F || c == 0xFE0E || (0x1F3FB...0x1F3FF).contains(c) {
                cp = stepBackCodePoint()
            }
            if let c = cp, (0x1F1E6...0x1F1FF).contains(c), idx >= 2 {
                let prev = chars[idx - 1].unicodeScalars.first.map { Int($0.value) }
                if let p = prev, (0x1F1E6...0x1F1FF).contains(p) { _ = stepBackCodePoint() }
            }
            while idx > 0, chars[idx - 1].unicodeScalars.first?.value == 0x200D {
                _ = stepBackCodePoint()
                var next = stepBackCodePoint()
                while let c = next, c == 0xFE0F || c == 0xFE0E || (0x1F3FB...0x1F3FF).contains(c) {
                    next = stepBackCodePoint()
                }
            }
        }

        withProxyMutation {
            for _ in 0..<max(1, deleteCount) { proxy.deleteBackward() }
        }
    }

    // MARK: - Host text sync

    private func withProxyMutation(_ body: () -> Void) {
        isMutatingHostText = true
        lastOwnProxyMutationMs = nowMs
        body()
        isMutatingHostText = false
    }

    private func insertTextRespectingMarked(_ text: String) {
        if markedTextDisplay.isEmpty {
            withProxyMutation { textDocumentProxy.insertText(text) }
        } else {
            commitText(text)
        }
    }

    private func syncMarkedText(_ display: String) {
        guard shouldUseNativePreedit, !display.isEmpty else {
            clearMarkedText()
            return
        }
        guard display != markedTextDisplay else { return }
        let length = (display as NSString).length
        withProxyMutation {
            textDocumentProxy.setMarkedText(display,
                                            selectedRange: NSRange(location: length, length: 0))
        }
        markedTextDisplay = display
    }

    private func clearMarkedText() {
        guard !markedTextDisplay.isEmpty else { return }
        withProxyMutation {
            textDocumentProxy.setMarkedText("", selectedRange: NSRange(location: 0, length: 0))
            textDocumentProxy.unmarkText()
        }
        markedTextDisplay = ""
    }

    private func commitText(_ text: String) {
        guard !text.isEmpty else { return }
        if markedTextDisplay.isEmpty {
            withProxyMutation { textDocumentProxy.insertText(text) }
            return
        }
        let length = (text as NSString).length
        withProxyMutation {
            textDocumentProxy.setMarkedText(text, selectedRange: NSRange(location: length, length: 0))
            textDocumentProxy.unmarkText()
        }
        markedTextDisplay = ""
    }

    // MARK: - Composition & candidates

    private func refreshCandidates() {
        let raw = composingBuffer
        let mode = CatSkinStore.shared.layoutMode
        if raw.isEmpty {
            clearComposingInternal()
            return
        }
        barMode = .pinyin
        if mode == .pinyin9 {
            let res = pinyinEngine.queryT9(raw, pinnedSyllable: pinnedT9Syllable)
            currentCandidates = res.candidates
            let items = res.candidates.map {
                QKCandidateView.Item(text: $0.text, isEmoji: $0.isEmoji)
            }
            topBar.showCandidates(res.displayPinyin, items)
            syncMarkedText(res.displayPinyin)
        } else {
            currentCandidates = pinyinEngine.queryEnhanced(raw)
            let display = pinyinEngine.formatComposing(raw)
            let items = currentCandidates.map {
                QKCandidateView.Item(text: $0.text, isEmoji: $0.isEmoji)
            }
            topBar.showCandidates(display, items)
            syncMarkedText(display)
        }
        refreshActionLabel()
    }

    private func refreshActionLabel() {
        let copy = AppStrings.current()
        defaultActionLabel = copy.keySend
        lettersActionKey?.setTitle(
            composingBuffer.isEmpty ? defaultActionLabel : copy.keyConfirm,
            fontSize: 15.5)
    }

    private func commitCandidate(_ candidate: Candidate) {
        commitText(candidate.text)
        pinyinEngine.recordSelection(candidate.text)
        let consumed = min(max(candidate.consumedLen, 0), composingBuffer.count)
        if consumed == 0 || consumed == composingBuffer.count {
            clearComposingInternal()
        } else {
            composingBuffer.removeFirst(consumed)
            if CatSkinStore.shared.layoutMode == .pinyin9 { pinnedT9Syllable = nil }
            refreshCandidates()
        }
    }

    private func commitComposingIfNeeded() {
        guard !composingBuffer.isEmpty else {
            clearMarkedText()
            return
        }
        let text = (CatSkinStore.shared.layoutMode == .pinyin9 && !currentCandidates.isEmpty)
            ? currentCandidates[0].text : composingBuffer
        commitText(text)
        clearComposingInternal()
    }

    private func clearComposingInternal() {
        clearMarkedText()
        composingBuffer = ""
        pinnedT9Syllable = nil
        currentCandidates = []
        barMode = .none
        topBar.showToolbar()
        refreshActionLabel()
    }

    private func resetComposing() { clearComposingInternal() }
}

// MARK: - QKTopBarDelegate

extension KeyboardViewController: QKTopBarDelegate {
    func topBar(_ bar: QKTopBar, didTap slot: QKTopBar.Slot) {
        switch slot {
        case .layouts:
            commitComposingIfNeeded()
            showPanel(activePanel == .layouts ? .letters : .layouts)
        case .cats:
            commitComposingIfNeeded()
            showPanel(activePanel == .cats ? activeTypingPanel() : .cats)
        case .emoji:
            commitComposingIfNeeded()
            showPanel(activePanel == .emoji ? activeTypingPanel() : .emoji)
        case .settings:
            commitComposingIfNeeded()
            showPanel(activePanel == .settings ? activeTypingPanel() : .settings)
        case .sound:
            CatSkinStore.shared.isSoundEnabled.toggle()
            bar.syncSoundIcon()
        case .hide:
            resetComposing()
            dismissKeyboard()
        }
    }

    private func activeTypingPanel() -> PanelKind {
        CatSkinStore.shared.layoutMode == .pinyin9 ? .nine : .letters
    }

    func topBar(_ bar: QKTopBar, didSelectCandidateAt index: Int) {
        switch barMode {
        case .pinyin:
            guard index < currentCandidates.count else { return }
            commitCandidate(currentCandidates[index])
        case .punctuation:
            guard index < punctSymbols.count else { return }
            insertTextRespectingMarked(punctSymbols[index])
            barMode = .none
            topBar.showToolbar()
        case .expression:
            guard !exprBuffer.isEmpty else { return }
            if index == 1, let value = ExprEvaluator.evaluate(exprBuffer) {
                insertTextRespectingMarked(ExprEvaluator.format(value))
            } else if let value = ExprEvaluator.evaluate(exprBuffer) {
                insertTextRespectingMarked("\(exprBuffer)=\(ExprEvaluator.format(value))")
            } else {
                insertTextRespectingMarked(exprBuffer)
            }
            exprBuffer = ""
            barMode = .none
            topBar.showToolbar()
        case .none:
            break
        }
    }

    func topBarDidRequestHide(_ bar: QKTopBar) {
        if activePanel == .numbers {
            exprBuffer = ""
        }
        clearComposingInternal()
    }
}

// MARK: - Cursor-pan gesture (quanpin parity: slide anywhere except
// the delete keys to move the caret; no hint bar)

extension KeyboardViewController: UIGestureRecognizerDelegate {
    @objc private func cursorPanned(_ gesture: UIPanGestureRecognizer) {
        guard composingBuffer.isEmpty && exprBuffer.isEmpty else { return }
        let translation = gesture.translation(in: view)
        gesture.setTranslation(.zero, in: view)
        cursorPanAccumulator += translation.x
        let step: CGFloat = 14
        while cursorPanAccumulator >= step {
            textDocumentProxy.adjustTextPosition(byCharacterOffset: 1)
            cursorPanAccumulator -= step
        }
        while cursorPanAccumulator <= -step {
            textDocumentProxy.adjustTextPosition(byCharacterOffset: -1)
            cursorPanAccumulator += step
        }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldReceive touch: UITouch) -> Bool {
        // Cursor panning only starts on the key caps: swipes that
        // begin on the delete keys belong to the slide gestures
        // there, and swipes on the top bar / side panels belong to
        // their own scroll views.
        var target = touch.view
        while let current = target {
            if let key = current as? QKKeyButton {
                return !key.blocksCursorPan
            }
            if current is QKTopBar {
                return false
            }
            target = current.superview
        }
        return false
    }
}
