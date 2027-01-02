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
                        colors: CatKeyboardColors,
                        onTap: @escaping () -> Void) -> QKKeyButton {
        let key = QKKeyButton()
        key.setTitle(title, fontSize: fontSize)
        key.feedback = feedback
        key.onTap = onTap
        key.applyStyle(colors: colors, role: role, darkMode: CatSkinStore.shared.isDarkMode)
        return key
    }

    // MARK: - 26-key letters (pinyin / english share geometry)

    static func letters26(mode: KeyboardLayoutMode,
                          uppercase: Bool,
                          colors: CatKeyboardColors,
                          copy: LocalizedCopy,
                          actionLabel: String,
                          onActionKeyBuilt: ((QKKeyButton) -> Void)? = nil,
                          onTap: @escaping (String) -> Void,
                          onShift: @escaping () -> Void,
                          onDelete: @escaping () -> Void,
                          onSymbols: @escaping () -> Void,
                          onComma: @escaping () -> Void,
                          onPeriod: @escaping () -> Void,
                          onSpace: @escaping () -> Void,
                          onLangToggle: @escaping () -> Void,
                          onAction: @escaping () -> Void) -> UIView {
        let isChinese = mode == .pinyin26
        let letters1 = "QWERTYUIOP".map { String($0) }
        let letters2 = "ASDFGHJKL".map { String($0) }
        let letters3 = "ZXCVBNM".map { String($0) }
        let display: (String) -> String = { uppercase ? $0 : $0.lowercased() }

        let row1 = rowStack(letters1.map { ch in
            makeKey(title: display(ch), role: .letter, colors: colors,
                    onTap: { onTap(ch) })
        })
        row1.distribution = .fillEqually

        let leftSpacer = UIView()
        leftSpacer.widthAnchor.constraint(equalToConstant: 16).isActive = true
        let rightSpacer = UIView()
        rightSpacer.widthAnchor.constraint(equalToConstant: 16).isActive = true
        let row2 = rowStack([leftSpacer] + letters2.map { ch in
            makeKey(title: display(ch), role: .letter, colors: colors,
                    onTap: { onTap(ch) })
        } + [rightSpacer])
        equalize(row2, letterRange: 1..<(1 + letters2.count))

        let shift = makeKey(title: uppercase ? "⇪" : "⇧", role: .function,
                            feedback: .action, fontSize: 19, colors: colors,
                            onTap: onShift)
        shift.widthAnchor.constraint(equalToConstant: 44).isActive = true
        let delete = makeKey(title: "⌫", role: .function, feedback: .delete,
                             fontSize: 19, colors: colors, onTap: onDelete)
        delete.isDeleteRepeat = true
        delete.widthAnchor.constraint(equalToConstant: 44).isActive = true
        let row3 = rowStack([shift] + letters3.map { ch in
            makeKey(title: display(ch), role: .letter, colors: colors,
                    onTap: { onTap(ch) })
        } + [delete])
        equalize(row3, letterRange: 1..<(1 + letters3.count))

        let commaKey = makeKey(title: isChinese ? "，" : ",", role: .letter,
                               feedback: .other, fontSize: 19, colors: colors,
                               onTap: onComma)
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
                              fontSize: 14, colors: colors, onTap: onSymbols)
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
