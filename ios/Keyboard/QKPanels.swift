import UIKit

/// Builds the key-area panels in the quanpin-keyboard
/// structure: vertical stack of horizontal row stacks
/// (spacing 10 / 5, margins 4-6), equal-width letter keys
/// with spacer-anchored function keys. All builders return
/// plain UIViews; the controller wires the closures.
enum QKPanels {

    static func verticalStack(_ rows: [UIView]) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: rows)
        stack.axis = .vertical
        stack.spacing = 10
        stack.distribution = .fillEqually
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 4, left: 6, bottom: 6, right: 6)
        return stack
    }

    static func rowStack(_ views: [UIView], spacing: CGFloat = 5) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .horizontal
        stack.spacing = spacing
        stack.distribution = .fill
        return stack
    }

    /// Equal-width letters between fixed-width edge keys,
    /// quanpin-style: the first letter key anchors the rest.
    static func equalize(_ row: UIStackView, letterRange: Range<Int>) {
        let views = row.arrangedSubviews
        guard letterRange.lowerBound < views.count,
              letterRange.upperBound <= views.count else { return }
        let letters = views[letterRange]
        guard let first = letters.first else { return }
        for view in letters.dropFirst() {
            view.widthAnchor.constraint(equalTo: first.widthAnchor).isActive = true
        }
    }

    static func makeKey(title: String,
                        role: QKKeyButton.KeyRole,
                        feedback: KeyFeedbackType = .letter,
                        fontSize: CGFloat? = nil,
                        alternate: String? = nil,
                        colors: CatKeyboardColors,
                        onTap: @escaping () -> Void,
                        onAlternate: (() -> Void)? = nil) -> QKKeyButton {
        let key = QKKeyButton()
        key.setTitle(title, fontSize: fontSize)
        key.feedback = feedback
        key.onTap = onTap
        if let alternate {
            key.alternate = alternate
            key.onAlternate = onAlternate
        }
        key.applyStyle(colors: colors, role: role, darkMode: CatSkinStore.shared.isDarkMode)
        return key
    }

    // MARK: - 26-key letters (pinyin / english share geometry)

    /// quanpin swipe-up alternates: digits on row 1, symbols on
    /// rows 2-3. Swiping up inserts the char directly.
    static let row2Alternates = ["-", "/", ":", ";", "(", ")", "~", "“", "”"]
    static let row3Alternates = ["@", "#", "¥", "、", "？", "！", "…"]

    static func letters26(mode: KeyboardLayoutMode,
                          uppercase: Bool,
                          colors: CatKeyboardColors,
                          copy: LocalizedCopy,
                          actionLabel: String,
                          onActionKeyBuilt: ((QKKeyButton) -> Void)? = nil,
                          onTap: @escaping (String) -> Void,
                          onShift: @escaping () -> Void,
                          onDelete: @escaping () -> Void,
                          onSwipeDeleteLeft: (() -> Void)? = nil,
                          onSwipeDeleteRestore: (() -> Void)? = nil,
                          onNumbers: @escaping () -> Void,
                          onComma: @escaping () -> Void,
                          onHoldComma: @escaping () -> Void,
                          onPeriod: @escaping () -> Void,
                          onSpace: @escaping () -> Void,
                          onLangToggle: @escaping () -> Void,
                          onAction: @escaping () -> Void,
                          onDirectInsert: @escaping (String) -> Void) -> UIView {
        let isChinese = mode == .pinyin26
        let letters1 = "QWERTYUIOP".map { String($0) }
        let letters2 = "ASDFGHJKL".map { String($0) }
        let letters3 = "ZXCVBNM".map { String($0) }
        let digits = "1234567890".map { String($0) }
        let display: (String) -> String = { uppercase ? $0 : $0.lowercased() }

        let row1 = rowStack(letters1.enumerated().map { idx, ch in
            let key = makeKey(title: display(ch), role: .letter,
                              alternate: digits[idx], colors: colors,
                              onTap: { onTap(ch) },
                              onAlternate: { onDirectInsert(digits[idx]) })
            key.soundRow = 1
            return key
        })
        row1.distribution = .fillEqually

        let leftSpacer = UIView()
        leftSpacer.widthAnchor.constraint(equalToConstant: 16).isActive = true
        let rightSpacer = UIView()
        rightSpacer.widthAnchor.constraint(equalToConstant: 16).isActive = true
        let row2 = rowStack([leftSpacer] + letters2.enumerated().map { idx, ch in
            let key = makeKey(title: display(ch), role: .letter,
                              alternate: row2Alternates[idx], colors: colors,
                              onTap: { onTap(ch) },
                              onAlternate: { onDirectInsert(row2Alternates[idx]) })
            key.soundRow = 2
            return key
        } + [rightSpacer])
        equalize(row2, letterRange: 1..<(1 + letters2.count))

        let shift = makeKey(title: uppercase ? "⇪" : "⇧", role: .function,
                            feedback: .action, fontSize: 19, colors: colors,
                            onTap: onShift)
        shift.widthAnchor.constraint(equalToConstant: 44).isActive = true
        let delete = makeKey(title: "⌫", role: .function, feedback: .delete,
                             fontSize: 19, colors: colors, onTap: onDelete)
        delete.isDeleteRepeat = true
        delete.blocksCursorPan = true
        delete.onSwipeDeleteLeft = onSwipeDeleteLeft
        delete.onSwipeDeleteRestore = onSwipeDeleteRestore
        delete.widthAnchor.constraint(equalToConstant: 44).isActive = true
        let row3 = rowStack([shift] + letters3.enumerated().map { idx, ch in
            let key = makeKey(title: display(ch), role: .letter,
                              alternate: row3Alternates[idx], colors: colors,
                              onTap: { onTap(ch) },
                              onAlternate: { onDirectInsert(row3Alternates[idx]) })
            key.soundRow = 3
            return key
        } + [delete])
        equalize(row3, letterRange: 1..<(1 + letters3.count))

        let commaKey = makeKey(title: isChinese ? "，" : ",", role: .letter,
                               feedback: .other, fontSize: 19, colors: colors,
                               onTap: onComma)
        commaKey.holdAction = onHoldComma
        commaKey.widthAnchor.constraint(equalToConstant: 44).isActive = true
        let space = makeKey(title: "", role: .letter, feedback: .space,
                            colors: colors, onTap: onSpace)
        let periodKey = makeKey(title: isChinese ? "。" : ".", role: .letter,
                                feedback: .other, fontSize: 19, colors: colors,
                                onTap: onPeriod)
        periodKey.widthAnchor.constraint(equalToConstant: 44).isActive = true
        let langKey = makeKey(title: "中/英", role: .function, feedback: .action,
                              fontSize: 14, colors: colors, onTap: onLangToggle)
        langKey.widthAnchor.constraint(equalToConstant: 58).isActive = true
        let action = makeKey(title: actionLabel, role: .action, feedback: .action,
                             fontSize: 15.5, colors: colors, onTap: onAction)
        action.widthAnchor.constraint(equalToConstant: 68).isActive = true
        onActionKeyBuilt?(action)
        let symbols = makeKey(title: "123", role: .function, feedback: .action,
                              fontSize: 14, colors: colors, onTap: onNumbers)
        symbols.widthAnchor.constraint(equalToConstant: 44).isActive = true

        let bottom = rowStack([symbols, commaKey, space, periodKey,
                               langKey, action], spacing: 5)

        return verticalStack([row1, row2, row3, bottom])
    }

    // MARK: - Nine-grid pinyin

    static func nineGrid(colors: CatKeyboardColors,
                         onTapDigit: @escaping (String) -> Void,
                         onDelete: @escaping () -> Void,
                         onSymbols: @escaping () -> Void,
                         onComma: @escaping () -> Void,
                         onHoldComma: @escaping () -> Void,
                         onPeriod: @escaping () -> Void,
                         onSpace: @escaping () -> Void,
                         onLangToggle: @escaping () -> Void,
                         onAction: @escaping () -> Void) -> UIView {
        func digitKey(_ label: String, _ sub: String) -> QKKeyButton {
            let key = makeKey(title: label, role: .letter, fontSize: 20,
                              colors: colors) { onTapDigit(label) }
            if !sub.isEmpty {
                key.subLabel.text = sub
                key.subLabel.isHidden = false
            }
            return key
        }
        let delete = makeKey(title: "⌫", role: .function, feedback: .delete,
                             fontSize: 19, colors: colors, onTap: onDelete)
        delete.isDeleteRepeat = true
        delete.widthAnchor.constraint(equalToConstant: 52).isActive = true
        let r1 = rowStack([
            digitKey("1", ""), digitKey("2", "ABC"), digitKey("3", "DEF"),
            rowSpacer(52), delete
        ])
        let d4 = digitKey("4", "GHI"); let d5 = digitKey("5", "JKL"); let d6 = digitKey("6", "MNO")
        let r2 = rowStack([d4, d5, d6])
        let d7 = digitKey("7", "PQRS"); let d8 = digitKey("8", "TUV"); let d9 = digitKey("9", "WXYZ")
        let r3 = rowStack([d7, d8, d9])
        let symbols = makeKey(title: "符", role: .function, feedback: .action,
                              fontSize: 16, colors: colors, onTap: onSymbols)
        symbols.widthAnchor.constraint(equalToConstant: 52).isActive = true
        let commaKey = makeKey(title: "，", role: .letter, feedback: .other,
                               fontSize: 19, colors: colors, onTap: onComma)
        commaKey.holdAction = onHoldComma
        commaKey.widthAnchor.constraint(equalToConstant: 46).isActive = true
        let space = makeKey(title: "", role: .letter, feedback: .space,
                            colors: colors, onTap: onSpace)
        let periodKey = makeKey(title: "。", role: .letter, feedback: .other,
                                fontSize: 19, colors: colors, onTap: onPeriod)
        periodKey.widthAnchor.constraint(equalToConstant: 46).isActive = true
        let langKey = makeKey(title: "中/英", role: .function, feedback: .action,
                              fontSize: 13.5, colors: colors, onTap: onLangToggle)
        langKey.widthAnchor.constraint(equalToConstant: 56).isActive = true
        let action = makeKey(title: "发送", role: .action, feedback: .action,
                             fontSize: 15, colors: colors, onTap: onAction)
        action.widthAnchor.constraint(equalToConstant: 62).isActive = true
        let bottom = rowStack([symbols, commaKey, space, periodKey,
                               langKey, action], spacing: 5)
        return verticalStack([r1, r2, r3, bottom])
    }

    static func rowSpacer(_ width: CGFloat) -> UIView {
        let view = UIView()
        view.widthAnchor.constraint(equalToConstant: width).isActive = true
        return view
    }

    // MARK: - Symbols grid

    static let symbolRows: [[String]] = [
        ["，", "。", "？", "！", "：", "；", "、", "～", "…", "·"],
        ["＠", "＃", "＆", "＊", "（", "）", "【", "】", "《", "》"],
        ["＋", "－", "×", "÷", "=", "%", "$", "¥", "€", "£"],
        ["“", "”", "‘", "’", "「", "」", "『", "』", "〔", "〕"],
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
        ["《", "⟩", "↑", "↓", "←", "→", "℃", "°", "‰", "§"]
    ]

    static func symbolsPanel(colors: CatKeyboardColors,
                             onTapSymbol: @escaping (String) -> Void,
                             onBack: @escaping () -> Void) -> UIView {
        var rows: [UIView] = []
        for line in symbolRows {
            let row = rowStack(line.map { symbol in
                makeKey(title: symbol, role: .letter, fontSize: 17,
                        colors: colors) { onTapSymbol(symbol) }
            })
            row.distribution = .fillEqually
            rows.append(row)
        }
        let back = makeKey(title: "返回", role: .function, feedback: .action,
                           fontSize: 15, colors: colors, onTap: onBack)
        back.widthAnchor.constraint(equalToConstant: 72).isActive = true
        let spacer = UIView()
        let bottom = rowStack([back, spacer], spacing: 5)
        rows.append(bottom)
        let stack = verticalStack(rows)
        stack.spacing = 7
        return stack
    }

    // MARK: - Emoji grid (scrollable, 8 per row)

    static func emojiPanel(emojis: [String],
                           colors: CatKeyboardColors,
                           onTapEmoji: @escaping (String) -> Void,
                           onBack: @escaping () -> Void) -> UIView {
        let scroll = UIScrollView()
        scroll.showsVerticalScrollIndicator = false
        scroll.alwaysBounceVertical = true

        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 6
        grid.isLayoutMarginsRelativeArrangement = true
        grid.layoutMargins = UIEdgeInsets(top: 4, left: 6, bottom: 8, right: 6)
        scroll.addSubview(grid)
        grid.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: scroll.topAnchor),
            grid.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            grid.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            grid.widthAnchor.constraint(equalTo: scroll.widthAnchor, constant: -12)
        ])

        var index = 0
        while index < emojis.count {
            let chunk = Array(emojis[index..<min(index + 8, emojis.count)])
            let row = rowStack(chunk.map { emoji in
                makeKey(title: emoji, role: .letter, fontSize: 24,
                        colors: colors) { onTapEmoji(emoji) }
            })
            row.distribution = .fillEqually
            row.heightAnchor.constraint(equalToConstant: 44).isActive = true
            grid.addArrangedSubview(row)
            index += 8
        }

        let back = makeKey(title: "返回", role: .function, feedback: .action,
                           fontSize: 15, colors: colors, onTap: onBack)
        back.widthAnchor.constraint(equalToConstant: 72).isActive = true
        let bottomBar = rowStack([back, UIView()], spacing: 5)
        bottomBar.heightAnchor.constraint(equalToConstant: 42).isActive = true

        let outer = UIStackView(arrangedSubviews: [scroll, bottomBar])
        outer.axis = .vertical
        outer.spacing = 4
        return outer
    }
}

// MARK: - Numbers panel (math expressions)

extension QKPanels {

    /// Number pad in the quanpin style: digits/operators build an
    /// expression in the candidate bar ("1+1=2 / 2"),「符」opens the
    /// full symbol page,「返回」goes back to the letters.
    static func numbersPanel(colors: CatKeyboardColors,
                             onExprKey: @escaping (String) -> Void,
                             onEquals: @escaping () -> Void,
                             onDelete: @escaping () -> Void,
                             onSymbols: @escaping () -> Void,
                             onBack: @escaping () -> Void,
                             onAction: @escaping () -> Void) -> UIView {
        func exprKey(_ label: String, fontSize: CGFloat = 19,
                     feedback: KeyFeedbackType = .other) -> QKKeyButton {
            makeKey(title: label, role: .letter, feedback: feedback,
                    fontSize: fontSize, colors: colors) { onExprKey(label) }
        }
        let delete = makeKey(title: "⌫", role: .function, feedback: .delete,
                             fontSize: 19, colors: colors, onTap: onDelete)
        delete.isDeleteRepeat = true
        delete.blocksCursorPan = true
        delete.widthAnchor.constraint(equalToConstant: 52).isActive = true
        let r1 = rowStack([exprKey("1"), exprKey("2"), exprKey("3"),
                           exprKey("4"), exprKey("5"), delete])
        r1.distribution = .fillEqually

        let symbols = makeKey(title: "符", role: .function, feedback: .action,
                              fontSize: 16, colors: colors, onTap: onSymbols)
        symbols.widthAnchor.constraint(equalToConstant: 52).isActive = true
        let r2 = rowStack([exprKey("6"), exprKey("7"), exprKey("8"),
                           exprKey("9"), exprKey("0"), symbols])
        r2.distribution = .fillEqually

        let r3 = rowStack([exprKey("("), exprKey(")"), exprKey("+"),
                           exprKey("-"), exprKey("×"), exprKey("÷")])
        r3.distribution = .fillEqually

        let back = makeKey(title: "返回", role: .function, feedback: .action,
                           fontSize: 15, colors: colors, onTap: onBack)
        back.widthAnchor.constraint(equalToConstant: 62).isActive = true
        let dot = exprKey(".", fontSize: 19)
        dot.widthAnchor.constraint(equalToConstant: 44).isActive = true
        let equals = makeKey(title: "=", role: .function, feedback: .action,
                             fontSize: 19, colors: colors, onTap: onEquals)
        equals.widthAnchor.constraint(equalToConstant: 52).isActive = true
        let action = makeKey(title: "发送", role: .action, feedback: .action,
                             fontSize: 15, colors: colors, onTap: onAction)
        action.widthAnchor.constraint(equalToConstant: 66).isActive = true
        let r4 = rowStack([back, dot, equals, action], spacing: 5)

        let stack = verticalStack([r1, r2, r3, r4])
        stack.spacing = 9
        return stack
    }

    /// Clipboard history panel: pasteboard snapshots (Full Access
    /// required to read), tap inserts, long list scrolls.
    static func clipboardPanel(colors: CatKeyboardColors, dark: Bool,
                               entries: [String],
                               onTapEntry: @escaping (Int) -> Void,
                               onClear: @escaping () -> Void,
                               onBack: @escaping () -> Void) -> UIView {
        var cards: [UIView] = []
        if entries.isEmpty {
            cards.append(QKSidePanels.card(
                title: "剪贴板还没有内容",
                subtitle: "复制文字后回到键盘即可看到历史（需开启「允许完全访问」）",
                colors: colors, dark: dark, onTap: {}))
        } else {
            for (idx, entry) in entries.enumerated() {
                let preview = entry.replacingOccurrences(of: "\n", with: " ")
                let shown = preview.count > 40
                    ? String(preview.prefix(40)) + "…" : preview
                cards.append(QKSidePanels.card(
                    title: shown,
                    colors: colors, dark: dark) { onTapEntry(idx) })
            }
        }
        let clear = QKSidePanels.card(title: "清空剪贴板历史",
                                      colors: colors, dark: dark,
                                      onTap: onClear)
        cards.append(clear)
        let back = makeKey(title: "返回", role: .function, feedback: .action,
                           fontSize: 15, colors: colors, onTap: onBack)
        back.widthAnchor.constraint(equalToConstant: 72).isActive = true
        let bottomBar = rowStack([back, UIView()], spacing: 5)
        bottomBar.heightAnchor.constraint(equalToConstant: 42).isActive = true

        let scroll = QKSidePanels.cardContainer()
        _ = QKSidePanels.stack(in: scroll, cards: cards)
        let outer = UIStackView(arrangedSubviews: [scroll, bottomBar])
        outer.axis = .vertical
        outer.spacing = 4
        return outer
    }
}
