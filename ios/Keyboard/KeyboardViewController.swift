import UIKit

/// Root input view that advertises the standard system keyboard click (UIInputViewAudioFeedback).
/// `UIDevice.current.playInputClick()` only produces the click while a visible input view returns
/// `true` for `enableInputClicksWhenVisible`.
final class CatInputView: UIView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}

/// UIInputViewController port of CatInputMethodService.kt.
/// All typing data stays local: no network, no analytics, no keyboard logging.
final class KeyboardViewController: UIInputViewController {

    private let soundEngine = CatSoundEngine()
    private let pinyinEngine = OfflinePinyinEngine()
    private var container: CatKeyboardContainer!

    private var composingBuffer = ""
    private var pinnedT9Syllable: String? = nil
    private var currentCandidates: [Candidate] = []
    private var defaultActionLabel = "Send"
    private var isPrivacyField: Bool { CatSkinStore.shared.isPrivacyMode }

    /// Text currently shown in the host field as marked (preedit) text, or "" when none.
    private var markedTextDisplay = ""
    /// True while we are calling into textDocumentProxy from our own code.
    private var isMutatingHostText = false
    /// Timestamp of the last textDocumentProxy mutation; host change notifications may arrive
    /// synchronously or asynchronously after our own edits.
    private var lastOwnProxyMutationMs: Double = 0

    private let t9PunctCycle = ["，", "。", "？", "！", "@", "."]
    private var t9PunctIndex = 0
    private var lastT9PunctTapMs: Double = 0
    private var lastEnglishSpaceMs: Double = 0

    private var nowMs: Double { Date().timeIntervalSince1970 * 1000.0 }

    private var shouldUseNativePreedit: Bool {
        CatSkinStore.shared.isNativePreeditEnabled && !isPrivacyField
    }

    override func loadView() {
        view = CatInputView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = CatSkinStore.shared.isDarkMode
            ? CatKeyboardThemes.dark.background : CatKeyboardThemes.light.background

        container = CatKeyboardContainer(soundEngine: soundEngine)
        container.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(container)
        NSLayoutConstraint.activate([
            container.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            container.topAnchor.constraint(equalTo: view.topAnchor),
            container.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        preferredContentSize = CGSize(width: max(UIScreen.main.bounds.width, 320), height: 372)
        container.clipsToBounds = true

        container.onKeyPressed = { [weak self] key in self?.handleKey(key) }
        container.onCandidateSelected = { [weak self] cand in self?.commitCandidate(cand) }
        container.onDirectTextInsert = { [weak self] text in
            guard let self = self else { return }
            self.commitComposingIfNeeded()
            self.insertTextRespectingMarked(text)
        }
        container.onLayoutModeChanged = { [weak self] _ in self?.resetComposing() }
        container.onHideKeyboardRequested = { [weak self] in self?.dismissKeyboard() }
        container.onOpenSettingsRequested = { [weak self] in self?.openAppSettings() }

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.pinyinEngine.ensureLoaded()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        resetComposing()
        container.refreshLocalization()
        container.setCatSkin(CatSkinStore.shared.skin)
        container.setPrivacyMode(CatSkinStore.shared.isPrivacyMode)
        container.setFieldContext(preferAsciiEnglish: false)
        container.catOverlay.onWindowVisibilityChanged(visible: true)
        refreshActionLabel()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        container.catOverlay.onWindowVisibilityChanged(visible: false)
        container.onHideCleanup()
        resetComposing()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        // Host text changed. Our own setMarkedText/insertText calls can bounce back here (sync or
        // async), so ignore notifications that belong to our own mutations. Only external edits
        // (caret move, paste, selection change) drop the pending composition.
        guard !composingBuffer.isEmpty else { return }
        if isMutatingHostText || nowMs - lastOwnProxyMutationMs < 250 { return }
        if !markedTextDisplay.isEmpty {
            let context = textDocumentProxy.documentContextBeforeInput ?? ""
            if context.hasSuffix(markedTextDisplay) { return }
        }
        resetComposing()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let bounds = view.bounds
        guard bounds.height > 80 else { return }
        let sceneLandscape = view.window?.windowScene?.interfaceOrientation.isLandscape
        let landscape = sceneLandscape ?? (bounds.width > bounds.height)
        // iOS 26 draws the globe / dictation dock inside the extension's bounds. Reserve it
        // explicitly so the bottom key row is never covered, and ask for a WeChat-sized
        // keyboard (rows ~46pt) instead of the cramped 300pt request that shrank keys.
        let dock = max(view.safeAreaInsets.bottom, landscape ? 28 : 42)
        container.configure(landscape: landscape, bottomInset: dock)
        let desiredHeight: CGFloat = landscape ? 280 : 372
        if abs(preferredContentSize.height - desiredHeight) > 0.5 ||
            abs(preferredContentSize.width - bounds.width) > 0.5 {
            preferredContentSize = CGSize(width: bounds.width, height: desiredHeight)
        }
    }

    @objc private func openAppSettings() {
        // Keyboard extensions cannot launch the host App or open Settings URLs.
        // Insert a short setup hint directly into the active text field instead.
        commitComposingIfNeeded()
        insertTextRespectingMarked(CatSkinStore.shared.effectiveCopyLanguage == .zh
            ? "设置 → 通用 → 键盘 → 猫咪输入法 → 允许完全访问"
            : "Settings → General → Keyboard → Cat Keyboard → Allow Full Access")
    }

    // MARK: - Key Handling (1:1 port of handleKey)

    private func handleKey(_ key: KeySpec) {
        let mode = container.keyboardView.getLayoutMode()
        let proxy = textDocumentProxy

        switch key.code {
        case .char:
            let ch = key.value
            let isAsciiLetter = ch.count == 1 && ch.lowercased().first.map {
                ("a"..."z").contains($0)
            } ?? false
            // Privacy mode only hides the cat's eyes and paw marks; typing must keep working in
            // every layout (previously the guard made T9 digits dead keys while privacy was on).
            if mode == .pinyin26 && !container.keyboardView.isSymbols() && isAsciiLetter {
                composingBuffer += ch.lowercased()
                refreshCandidates()
            } else {
                commitComposingIfNeeded()
                insertTextRespectingMarked(ch)
                if container.keyboardView.isShift() && mode == .english26 {
                    container.keyboardView.setShift(false)
                }
            }

        case .t9Digit:
            let digit = key.value
            if digit.count == 1, ("2"..."9").contains(digit.first!) {
                composingBuffer += digit
                pinnedT9Syllable = nil
                refreshCandidates()
            }

        case .t9Syllable:
            if !composingBuffer.isEmpty && !key.value.isEmpty {
                pinnedT9Syllable = pinnedT9Syllable?.lowercased() == key.value.lowercased() ? nil : key.value
                refreshCandidates()
            }

        case .t9Punct:
            commitComposingIfNeeded()
            let now = nowMs
            let prevPunct = t9PunctCycle[t9PunctIndex]
            let before = proxy.documentContextBeforeInput ?? ""
            if now - lastT9PunctTapMs < 650 && before.hasSuffix(prevPunct) {
                t9PunctIndex = (t9PunctIndex + 1) % t9PunctCycle.count
                withProxyMutation { proxy.deleteBackward() }
                insertTextRespectingMarked(t9PunctCycle[t9PunctIndex])
            } else {
                t9PunctIndex = 0
                insertTextRespectingMarked(t9PunctCycle[0])
            }
            lastT9PunctTapMs = now

        case .clearComposing:
            resetComposing()

        case .comma:
            commitComposingIfNeeded()
            insertTextRespectingMarked(key.value)

        case .backspace:
            if !composingBuffer.isEmpty {
                composingBuffer.removeLast()
                pinnedT9Syllable = nil
                refreshCandidates()
            } else {
                deleteOneGraphemeBeforeCursor()
            }

        case .space:
            if !composingBuffer.isEmpty {
                if let first = currentCandidates.first {
                    commitCandidate(first)
                } else {
                    // No candidate (e.g. raw letters with no match): commit the raw buffer first
                    // so it is not silently replaced when the space is inserted.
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

        case .shift:
            if mode == .english26 { container.keyboardView.setShift(!container.keyboardView.isShift()) }

        case .modeSymbols:
            commitComposingIfNeeded()
            container.keyboardView.setSymbolsMode(!container.keyboardView.isSymbols())

        case .langToggle:
            commitComposingIfNeeded()
            let next: KeyboardLayoutMode = mode.isChinese
                ? .english26 : CatSkinStore.shared.preferredChineseLayout
            container.applyLayoutMode(next, persist: true)

        case .action:
            if !composingBuffer.isEmpty {
                if let first = currentCandidates.first { commitCandidate(first) }
                else {
                    commitText(composingBuffer)
                    clearComposingInternal()
                }
            } else {
                insertTextRespectingMarked("\n")
            }
        }
    }

    /// Best-effort grapheme-cluster deletion using documentContextBeforeInput when available.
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

    // MARK: - Host Text Synchronisation

    private func withProxyMutation(_ body: () -> Void) {
        isMutatingHostText = true
        lastOwnProxyMutationMs = nowMs
        body()
        isMutatingHostText = false
    }

    /// Inserts committed text, replacing any active marked (preedit) text instead of appending to it.
    private func insertTextRespectingMarked(_ text: String) {
        if markedTextDisplay.isEmpty {
            withProxyMutation { textDocumentProxy.insertText(text) }
        } else {
            commitText(text)
        }
    }

    /// Mirrors the on-screen composition into the host field as marked text (or clears it).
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

    /// Removes the marked text from the host without committing anything.
    private func clearMarkedText() {
        guard !markedTextDisplay.isEmpty else { return }
        withProxyMutation {
            textDocumentProxy.setMarkedText("", selectedRange: NSRange(location: 0, length: 0))
            textDocumentProxy.unmarkText()
        }
        markedTextDisplay = ""
    }

    /// Replaces the active marked text with final text and commits it (unmarks it).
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

    // MARK: - Composition & Candidates

    private func refreshCandidates() {
        let raw = composingBuffer
        let mode = container.keyboardView.getLayoutMode()
        if raw.isEmpty {
            clearComposingInternal()
            return
        }
        if mode == .pinyin9 {
            let res = pinyinEngine.queryT9(raw, pinnedSyllable: pinnedT9Syllable)
            currentCandidates = res.candidates
            container.updateCandidates(res.displayPinyin, res.candidates)
            container.setCandidateLengths(res.candidates.map { $0.consumedLen })
            container.keyboardView.setT9State(composing: true, syllables: res.matchedSyllables,
                                              pinned: pinnedT9Syllable)
            syncMarkedText(res.displayPinyin)
        } else {
            currentCandidates = pinyinEngine.query(raw)
            let display = pinyinEngine.formatComposing(raw)
            container.updateCandidates(display, currentCandidates)
            container.setCandidateLengths(currentCandidates.map { $0.consumedLen })
            container.keyboardView.setComposingActive(true)
            syncMarkedText(display)
        }
        refreshActionLabel()
    }

    private func refreshActionLabel() {
        let copy = AppStrings.current()
        defaultActionLabel = copy.keySend
        container.keyboardView.setActionLabel(composingBuffer.isEmpty ? defaultActionLabel : copy.keyConfirm)
    }

    private func commitCandidate(_ candidate: Candidate) {
        let mode = container.keyboardView.getLayoutMode()
        commitText(candidate.text)
        pinyinEngine.recordSelection(candidate.text)

        let consumed = min(max(candidate.consumedLen, 0), composingBuffer.count)
        if consumed == 0 || consumed == composingBuffer.count {
            // consumed == 0 would otherwise re-show the same candidates forever.
            clearComposingInternal()
        } else {
            composingBuffer.removeFirst(consumed)
            if mode == .pinyin9 { pinnedT9Syllable = nil }
            refreshCandidates()
        }
    }

    private func commitComposingIfNeeded() {
        guard !composingBuffer.isEmpty else {
            clearMarkedText()
            return
        }
        let mode = container.keyboardView.getLayoutMode()
        let text = (mode == .pinyin9 && !currentCandidates.isEmpty)
            ? currentCandidates[0].text : composingBuffer
        commitText(text)
        clearComposingInternal()
    }

    private func clearComposingInternal() {
        clearMarkedText()
        composingBuffer = ""
        pinnedT9Syllable = nil
        currentCandidates = []
        container.updateCandidates("", [])
        container.setCandidateLengths([])
        container.keyboardView.setT9State(composing: false, syllables: [], pinned: nil)
        container.keyboardView.setComposingActive(false)
        refreshActionLabel()
    }

    private func resetComposing() { clearComposingInternal() }
}
