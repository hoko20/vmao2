import UIKit

enum KeyCode {
    case char, t9Digit, t9Syllable, t9Punct
    case clearComposing, shift, backspace
    case modeSymbols, comma, space, langToggle, action
}

struct KeySpec {
    let code: KeyCode
    let label: String
    let value: String
    let subLabel: String
    let weight: CGFloat
    let isFunction: Bool
    let isAction: Bool
    let isHighlighted: Bool

    init(code: KeyCode, label: String, value: String? = nil, subLabel: String = "",
         weight: CGFloat = 1, isFunction: Bool = false, isAction: Bool = false,
         isHighlighted: Bool = false) {
        self.code = code
        self.label = label
        self.value = value ?? label
        self.subLabel = subLabel
        self.weight = weight
        self.isFunction = isFunction
        self.isAction = isAction
        self.isHighlighted = isHighlighted
    }
}

final class KeyBox {
    let spec: KeySpec
    var rect: CGRect = .zero
    init(_ spec: KeySpec) { self.spec = spec }
}

/// 1:1 UIKit/CoreGraphics port of CatKeyboardView.kt (3 layouts + symbols + T9 left filter).
final class CatKeyboardView: UIView {

    var onKeyTriggered: ((KeySpec, CGFloat, CGFloat, KeyFeedbackType) -> Void)?

    private var colors: CatKeyboardColors = CatKeyboardThemes.light
    private var layoutMode: KeyboardLayoutMode = .pinyin26
    private var isSymbolsMode = false
    private var forceAsciiSymbols = false
    private var isShiftOn = false
    private var isCompactLandscape = false
    private var actionLabel = "Send"
    private var copy: LocalizedCopy = AppStrings.current()
    private var isComposingActive = false
    private var t9Syllables: [String] = []
    private var pinnedT9Syllable: String? = nil

    private var rows: [[KeyBox]] = []
    private var activePointers: [UITouch: KeyBox] = [:]
    private var repeatTimer: Timer?
    private var repeatingBox: KeyBox?
    private var repeatTouch: UITouch?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        rebuildModel()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        rebuildModel()
    }

    deinit { stopBackspaceRepeat() }

    // MARK: - Configuration

    func setTheme(_ newColors: CatKeyboardColors) { colors = newColors; setNeedsDisplay() }
    func getLayoutMode() -> KeyboardLayoutMode { layoutMode }
    func isChinese() -> Bool { layoutMode.isChinese }
    func isSymbols() -> Bool { isSymbolsMode }
    func isShift() -> Bool { isShiftOn }

    func setLayoutMode(_ mode: KeyboardLayoutMode) {
        guard layoutMode != mode || isSymbolsMode else { return }
        layoutMode = mode
        isSymbolsMode = false
        forceAsciiSymbols = false
        if mode.isChinese { isShiftOn = false }
        t9Syllables = []
        pinnedT9Syllable = nil
        isComposingActive = false
        rebuildAndRelayout()
    }

    func setT9State(composing: Bool, syllables: [String], pinned: String?) {
        guard isComposingActive != composing || t9Syllables != syllables || pinnedT9Syllable != pinned else { return }
        isComposingActive = composing
        t9Syllables = syllables
        pinnedT9Syllable = pinned
        if layoutMode == .pinyin9 && !isSymbolsMode { rebuildAndRelayout() }
    }

    func setComposingActive(_ composing: Bool) {
        guard isComposingActive != composing else { return }
        isComposingActive = composing
        if layoutMode.isChinese && !isSymbolsMode { rebuildAndRelayout() }
    }

    func setShift(_ on: Bool) {
        guard isShiftOn != on else { return }
        isShiftOn = on
        rebuildAndRelayout()
    }

    func setSymbolsMode(_ symbols: Bool, forceAscii: Bool = false) {
        let nextForceAscii = symbols ? forceAscii : false
        guard isSymbolsMode != symbols || forceAsciiSymbols != nextForceAscii else { return }
        isSymbolsMode = symbols
        forceAsciiSymbols = nextForceAscii
        rebuildAndRelayout()
    }

    func setLocalizedCopy(_ newCopy: LocalizedCopy) {
        guard copy.lang != newCopy.lang else { return }
        copy = newCopy
        rebuildAndRelayout()
    }

    func setActionLabel(_ label: String) {
        guard actionLabel != label else { return }
        actionLabel = label
        rebuildAndRelayout()
    }

    func setCompactLandscape(_ compact: Bool) {
        guard isCompactLandscape != compact else { return }
        isCompactLandscape = compact
        setNeedsLayout()
    }

    func cancelAllTouches() {
        activePointers.removeAll()
        stopBackspaceRepeat()
        setNeedsDisplay()
    }

    private func rebuildAndRelayout() {
        rebuildModel()
        layoutKeys(bounds.size)
        setNeedsDisplay()
    }

    private func rebuildModel() {
        let modelRows: [[KeySpec]]
        if isSymbolsMode {
            modelRows = buildSymbolsRows()
        } else {
            switch layoutMode {
            case .pinyin9: modelRows = buildPinyin9Rows()
            case .pinyin26: modelRows = buildQwertyRows(chineseUppercase: true)
            case .english26: modelRows = buildQwertyRows(chineseUppercase: false)
            }
        }
        rows = modelRows.map { $0.map(KeyBox.init) }
    }

    private func buildQwertyRows(chineseUppercase: Bool) -> [[KeySpec]] {
        func makeLetterKey(_ ch: Character) -> KeySpec {
            if chineseUppercase {
                return KeySpec(code: .char, label: String(ch).uppercased(), value: String(ch))
            }
            let s = isShiftOn ? String(ch).uppercased() : String(ch)
            return KeySpec(code: .char, label: s, value: s)
        }
        let r1 = "qwertyuiop".map(makeLetterKey)
        let r2 = "asdfghjkl".map(makeLetterKey)
        var r3: [KeySpec] = []
        if chineseUppercase {
            if isComposingActive {
                r3.append(KeySpec(code: .clearComposing, label: copy.keyClear, weight: 1.48, isFunction: true))
            } else {
                r3.append(KeySpec(code: .char, label: "？", weight: 1.48, isFunction: true))
            }
        } else {
            r3.append(KeySpec(code: .shift, label: "⇧", weight: 1.48, isFunction: true))
        }
        "zxcvbnm".forEach { r3.append(makeLetterKey($0)) }
        r3.append(KeySpec(code: .backspace, label: "⌫", weight: 1.48, isFunction: true))

        // WeChat-style bottom row: [123] [，] [空格] [。] [中/英] [发送]
        let r4 = [
            KeySpec(code: .modeSymbols, label: "123", weight: 1.5, isFunction: true),
            KeySpec(code: .comma, label: chineseUppercase ? "，" : ",", weight: 0.95),
            KeySpec(code: .space, label: (!chineseUppercase && copy.lang == .en) ? copy.keySpace : "",
                    value: " ", weight: 3.45),
            KeySpec(code: .comma, label: chineseUppercase ? "。" : ".", weight: 0.95),
            KeySpec(code: .langToggle, label: "中/英", weight: 1.2, isFunction: true),
            KeySpec(code: .action, label: actionLabel, weight: 1.85, isAction: true)
        ]
        return [r1, r2, r3, r4]
    }

    private func buildPinyin9Rows() -> [[KeySpec]] {
        func leftSlot(_ rowIdx: Int) -> KeySpec {
            if isComposingActive && !t9Syllables.isEmpty {
                if rowIdx < t9Syllables.count {
                    let syl = t9Syllables[rowIdx]
                    let isPinned = pinnedT9Syllable?.lowercased() == syl.lowercased()
                    return KeySpec(code: .t9Syllable, label: syl.uppercased(), value: syl.lowercased(),
                                   weight: 0.95, isFunction: !isPinned, isHighlighted: isPinned)
                }
                return KeySpec(code: .clearComposing, label: "", value: "", weight: 0.95, isFunction: true)
            }
            let punct = ["，", "。", "？"][min(2, rowIdx)]
            return KeySpec(code: .char, label: punct, weight: 0.95, isFunction: true)
        }
        let r1 = [
            leftSlot(0),
            KeySpec(code: .t9Punct, label: "@ / .", value: "，", subLabel: "1", weight: 1.42),
            KeySpec(code: .t9Digit, label: "ABC", value: "2", subLabel: "2", weight: 1.42),
            KeySpec(code: .t9Digit, label: "DEF", value: "3", subLabel: "3", weight: 1.42),
            KeySpec(code: .backspace, label: "⌫", weight: 1.05, isFunction: true)
        ]
        let r2 = [
            leftSlot(1),
            KeySpec(code: .t9Digit, label: "GHI", value: "4", subLabel: "4", weight: 1.42),
            KeySpec(code: .t9Digit, label: "JKL", value: "5", subLabel: "5", weight: 1.42),
            KeySpec(code: .t9Digit, label: "MNO", value: "6", subLabel: "6", weight: 1.42),
            isComposingActive
                ? KeySpec(code: .clearComposing, label: copy.keyClear, weight: 1.05, isFunction: true)
                : KeySpec(code: .char, label: "！", weight: 1.05, isFunction: true)
        ]
        let r3 = [
            leftSlot(2),
            KeySpec(code: .t9Digit, label: "PQRS", value: "7", subLabel: "7", weight: 1.42),
            KeySpec(code: .t9Digit, label: "TUV", value: "8", subLabel: "8", weight: 1.42),
            KeySpec(code: .t9Digit, label: "WXYZ", value: "9", subLabel: "9", weight: 1.42),
            KeySpec(code: .modeSymbols, label: "123", weight: 1.05, isFunction: true)
        ]
        let r4 = [
            KeySpec(code: .modeSymbols, label: copy.keySymbols, weight: 0.95, isFunction: true),
            KeySpec(code: .comma, label: "，", weight: 0.95),
            KeySpec(code: .space, label: copy.keySpace, value: " ", weight: 2.50),
            KeySpec(code: .comma, label: "。", weight: 0.95),
            KeySpec(code: .langToggle, label: "中/英", weight: 1.15, isFunction: true),
            KeySpec(code: .action, label: actionLabel, weight: 1.35, isAction: true)
        ]
        return [r1, r2, r3, r4]
    }

    private func buildSymbolsRows() -> [[KeySpec]] {
        let cnMode = layoutMode.isChinese && !forceAsciiSymbols
        let r1 = "1234567890".map { KeySpec(code: .char, label: String($0)) }
        let r2 = (cnMode ? ["@", "#", "￥", "%", "&", "*", "-", "+", "(", ")"]
                         : ["@", "#", "$", "%", "&", "*", "-", "+", "(", ")"])
            .map { KeySpec(code: .char, label: $0) }
        var r3: [KeySpec] = []
        if cnMode {
            r3.append(KeySpec(code: .char, label: "。", weight: 1.2))
            ["！", "？", "：", "；", "“", "”", "、"].forEach { r3.append(KeySpec(code: .char, label: $0)) }
        } else {
            r3.append(KeySpec(code: .char, label: "!", weight: 1.2))
            ["?", ":", ";", "\"", "'", "/", "~"].forEach { r3.append(KeySpec(code: .char, label: $0)) }
        }
        r3.append(KeySpec(code: .backspace, label: "⌫", weight: 1.5, isFunction: true))
        let r4 = [
            KeySpec(code: .modeSymbols, label: copy.keyReturn, weight: 1.55, isFunction: true),
            KeySpec(code: .char, label: ".", weight: 1.0),
            KeySpec(code: .space, label: "", value: " ", weight: 3.85),
            KeySpec(code: .langToggle, label: "中/英", weight: 1.45, isFunction: true),
            KeySpec(code: .action, label: actionLabel, weight: 2.15, isAction: true)
        ]
        return [r1, r2, r3, r4]
    }

    // MARK: - Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutKeys(bounds.size)
    }

    private func layoutKeys(_ size: CGSize) {
        let w = size.width, h = size.height
        guard w > 0, h > 0, !rows.isEmpty else { return }
        let isNineGrid = (!isSymbolsMode && layoutMode == .pinyin9)
        let padX: CGFloat = isNineGrid ? 6 : 5
        let padTop: CGFloat = 6
        let padBottom: CGFloat = 5
        let hGap: CGFloat = isNineGrid ? 6.0 : 6.4
        let vGap: CGFloat = isNineGrid ? 9.0 : 9.5
        let rowCount = CGFloat(rows.count)
        let rawHeight = (h - padTop - padBottom - vGap * (rowCount - 1)) / rowCount
        // WeChat-like key height: 45-48pt on a 440pt-wide screen. Cap so extra height the
        // system grants becomes breathing room above the keys instead of giant keycaps.
        let rowHeight = min(52, max(28, rawHeight))
        let blockHeight = rowHeight * rowCount + vGap * (rowCount - 1)
        let topPad = padTop + max(0, (h - padBottom - padTop - blockHeight) / 2)

        for (rowIndex, row) in rows.enumerated() {
            let top = topPad + CGFloat(rowIndex) * (rowHeight + vGap)
            let totalWeight = row.reduce(CGFloat(0)) { $0 + $1.spec.weight }
            let sideExtra: CGFloat = (!isSymbolsMode && !isNineGrid && rowIndex == 1)
                ? (w - padX * 2) * 0.048 : 0
            let availW = w - (padX + sideExtra) * 2 - hGap * CGFloat(row.count - 1)
            var curX = padX + sideExtra
            for box in row {
                let kw = availW * (box.spec.weight / totalWeight)
                box.rect = CGRect(x: curX, y: top, width: kw, height: rowHeight)
                curX += kw + hGap
            }
        }
        setNeedsDisplay()
    }

    // MARK: - Drawing

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let corner: CGFloat = 8.5
        let shadowOffset: CGFloat = 1.0

        for row in rows {
            for box in row {
                let spec = box.spec
                let r = box.rect
                let isPressed = activePointers.values.contains { $0 === box }

                ctx.setFillColor(colors.keyShadow.cgColor)
                ctx.addPath(CGPath(roundedRect: CGRect(x: r.minX, y: r.minY + shadowOffset,
                                                       width: r.width, height: r.height),
                                   cornerWidth: corner, cornerHeight: corner, transform: nil))
                ctx.fillPath()

                let fill: UIColor
                if spec.isAction { fill = isPressed ? colors.actionKeyPressedBg : colors.actionKeyBg }
                else if spec.isHighlighted { fill = colors.firstCandidateBg }
                else if spec.isFunction { fill = isPressed ? colors.fnKeyPressedBg : colors.fnKeyBg }
                else { fill = isPressed ? colors.keyPressedBg : colors.keyBg }

                ctx.setFillColor(fill.cgColor)
                ctx.addPath(CGPath(roundedRect: r, cornerWidth: corner, cornerHeight: corner, transform: nil))
                ctx.fillPath()

                if spec.isHighlighted {
                    ctx.setStrokeColor(colors.actionKeyBg.cgColor)
                    ctx.setLineWidth(1.4)
                    ctx.addPath(CGPath(roundedRect: r, cornerWidth: corner, cornerHeight: corner, transform: nil))
                    ctx.strokePath()
                }

                let cx = r.midX, cy = r.midY
                switch spec.code {
                case .shift: drawShiftIcon(in: ctx, cx: cx, cy: cy)
                case .backspace: drawBackspaceIcon(in: ctx, cx: cx, cy: cy)
                case .langToggle: drawLangToggle(in: ctx, cx: cx, cy: cy)
                case .space:
                    if !spec.label.isEmpty { drawText(spec.label, atX: cx, atY: cy, size: 14,
                                                      color: colors.pinyinText.withAlphaComponent(0.57), bold: false) }
                case .comma:
                    let isCJK = spec.label == "，" || spec.label == "。"
                    drawText(spec.label, atX: cx + (isCJK ? 1.8 : 0), atY: cy - (isCJK ? 2.8 : 1.2),
                             size: 22, color: colors.keyText, bold: false)
                case .t9Digit, .t9Punct:
                    drawText(spec.label, atX: cx, atY: cy + 3.4,
                             size: spec.code == .t9Digit ? 19 : 16, color: colors.keyText, bold: false)
                    if !spec.subLabel.isEmpty {
                        drawText(spec.subLabel, atX: cx, atY: r.minY + 13, size: 11,
                                 color: colors.pinyinText.withAlphaComponent(0.63), bold: false)
                    }
                case .t9Syllable:
                    drawText(spec.label, atX: cx, atY: cy, size: 15.5,
                             color: spec.isHighlighted ? colors.firstCandidateText : colors.fnKeyText,
                             bold: spec.isHighlighted)
                default:
                    let isSmallFn = spec.isAction || spec.code == .modeSymbols ||
                        spec.code == .clearComposing || spec.label.count >= 2
                    if isSmallFn {
                        drawText(spec.label, atX: cx, atY: cy,
                                 size: spec.isAction ? 16.5 : 15,
                                 color: spec.isAction ? colors.actionKeyText : colors.fnKeyText, bold: false)
                    } else {
                        let opticalDx: CGFloat
                        switch spec.label {
                        case "，", "。", "、": opticalDx = 3.8
                        case "？", "！", "：", "；": opticalDx = 2.0
                        default: opticalDx = 0
                        }
                        drawText(spec.label, atX: cx + opticalDx, atY: cy,
                                 size: 22, color: spec.isFunction ? colors.fnKeyText : colors.keyText, bold: false)
                    }
                }
            }
        }
    }

    private func drawText(_ text: String, atX cx: CGFloat, atY cy: CGFloat,
                          size: CGFloat, color: UIColor, bold: Bool) {
        guard !text.isEmpty else { return }
        let font = bold ? UIFont.boldSystemFont(ofSize: size) : UIFont.systemFont(ofSize: size)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let str = text as NSString
        let sz = str.size(withAttributes: attrs)
        str.draw(at: CGPoint(x: cx - sz.width / 2, y: cy - sz.height / 2), withAttributes: attrs)
    }

    private func drawShiftIcon(in ctx: CGContext, cx: CGFloat, cy: CGFloat) {
        let active = isShiftOn && !isChinese()
        let path = CGMutablePath()
        path.move(to: CGPoint(x: cx, y: cy - 8.5))
        path.addLine(to: CGPoint(x: cx + 8.5, y: cy + 0.5))
        path.addLine(to: CGPoint(x: cx + 3.8, y: cy + 0.5))
        path.addLine(to: CGPoint(x: cx + 3.8, y: cy + 7.5))
        path.addLine(to: CGPoint(x: cx - 3.8, y: cy + 7.5))
        path.addLine(to: CGPoint(x: cx - 3.8, y: cy + 0.5))
        path.addLine(to: CGPoint(x: cx - 8.5, y: cy + 0.5))
        path.closeSubpath()
        ctx.addPath(path)
        if active {
            ctx.setFillColor(colors.actionKeyBg.cgColor)
            ctx.setStrokeColor(colors.actionKeyBg.cgColor)
            ctx.drawPath(using: .fillStroke)
        } else {
            ctx.setStrokeColor(colors.fnKeyText.cgColor)
            ctx.setLineWidth(1.55)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.strokePath()
        }
    }

    private func drawBackspaceIcon(in ctx: CGContext, cx: CGFloat, cy: CGFloat) {
        let w: CGFloat = 11, h: CGFloat = 7.2
        let path = CGMutablePath()
        path.move(to: CGPoint(x: cx - w, y: cy))
        path.addLine(to: CGPoint(x: cx - w * 0.42, y: cy - h))
        path.addLine(to: CGPoint(x: cx + w * 0.85, y: cy - h))
        path.addLine(to: CGPoint(x: cx + w * 0.85, y: cy + h))
        path.addLine(to: CGPoint(x: cx - w * 0.42, y: cy + h))
        path.closeSubpath()
        ctx.setStrokeColor(colors.fnKeyText.cgColor)
        ctx.setLineWidth(1.55)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.addPath(path)
        ctx.strokePath()
        let xr: CGFloat = 3.2, xcx = cx + 1.8
        ctx.move(to: CGPoint(x: xcx - xr, y: cy - xr))
        ctx.addLine(to: CGPoint(x: xcx + xr, y: cy + xr))
        ctx.move(to: CGPoint(x: xcx + xr, y: cy - xr))
        ctx.addLine(to: CGPoint(x: xcx - xr, y: cy + xr))
        ctx.strokePath()
    }

    private func drawLangToggle(in ctx: CGContext, cx: CGFloat, cy: CGFloat) {
        let cnActive = isChinese()
        let enUi = (copy.lang == .en)
        let leftLabel = enUi ? "EN" : "中"
        let rightLabel = enUi ? "中" : "英"
        let leftActive = enUi ? !cnActive : cnActive
        drawText(leftLabel, atX: cx - 11.5, atY: cy, size: leftActive ? 14.5 : 11.5,
                 color: colors.fnKeyText.withAlphaComponent(leftActive ? 1 : 0.53), bold: false)
        drawText("/", atX: cx + 1.5, atY: cy, size: 10.5,
                 color: colors.fnKeyText.withAlphaComponent(0.43), bold: false)
        drawText(rightLabel, atX: cx + 12, atY: cy, size: !leftActive ? 14.5 : 11.5,
                 color: colors.fnKeyText.withAlphaComponent(!leftActive ? 1 : 0.53), bold: false)
    }

    // MARK: - Touch Handling

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let p = touch.location(in: self)
            guard let hit = findKey(p.x, p.y) else { continue }
            if hit.spec.label.isEmpty && hit.spec.code != .space &&
                hit.spec.code != .backspace && hit.spec.code != .shift { continue }
            activePointers[touch] = hit
            dispatchKey(hit)
            if hit.spec.code == .backspace {
                repeatingBox = hit
                repeatTouch = touch
                repeatTimer?.invalidate()
                repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.28, repeats: false) { [weak self] _ in
                    self?.startBackspaceRepeat()
                }
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let bs = repeatingBox else { return }
        var stillOnBackspace = false
        for (touch, box) in activePointers where box === bs {
            let p = touch.location(in: self)
            let tol: CGFloat = 12
            if bs.rect.insetBy(dx: -tol, dy: -tol).contains(p) {
                stillOnBackspace = true
            } else {
                activePointers.removeValue(forKey: touch)
            }
        }
        if !stillOnBackspace { stopBackspaceRepeat(); setNeedsDisplay() }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let prev = activePointers.removeValue(forKey: touch)
            if prev === repeatingBox { stopBackspaceRepeat() }
        }
        setNeedsDisplay()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        cancelAllTouches()
    }

    private func startBackspaceRepeat() {
        repeatTimer?.invalidate()
        repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.062, repeats: true) { [weak self] _ in
            guard let self = self, let box = self.repeatingBox else { return }
            if let touch = self.repeatTouch, self.activePointers[touch] === box {
                self.dispatchKey(box)
            } else {
                self.stopBackspaceRepeat()
            }
        }
    }

    private func stopBackspaceRepeat() {
        repeatingBox = nil
        repeatTouch = nil
        repeatTimer?.invalidate()
        repeatTimer = nil
    }

    private func dispatchKey(_ box: KeyBox) {
        if box.spec.code == .clearComposing && box.spec.label.isEmpty { return }
        // Sound + haptics are fired by CatKeyboardContainer via CatSoundEngine (single source),
        // so a key press never produces a duplicate vibration.
        let fbType: KeyFeedbackType
        switch box.spec.code {
        case .backspace, .clearComposing: fbType = .delete
        case .space: fbType = .space
        case .action: fbType = .action
        case .char, .t9Digit, .t9Punct, .t9Syllable, .comma: fbType = .letter
        default: fbType = .other
        }
        onKeyTriggered?(box.spec, box.rect.midX, box.rect.midY, fbType)
    }

    private func findKey(_ x: CGFloat, _ y: CGFloat) -> KeyBox? {
        for row in rows {
            for box in row where box.rect.contains(CGPoint(x: x, y: y)) { return box }
        }
        var best: KeyBox? = nil
        var bestDist = CGFloat.greatestFiniteMagnitude
        for row in rows {
            for box in row {
                let dx = x - box.rect.midX
                let dy = y - box.rect.midY
                let d = dx * dx + dy * dy
                if d < bestDist { bestDist = d; best = box }
            }
        }
        return best
    }
}
