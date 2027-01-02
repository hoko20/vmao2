import UIKit

/// Lightweight key control in the quanpin-keyboard style:
/// fires on touch-down (rollover typing never loses keys),
/// long-press repeats for delete, single static press hook
/// shared by the cat overlay / sound engine. Styling comes
/// from CatKeyboardThemes (maobao palette).
final class QKKeyButton: UIControl {

    /// Decoration hook: notified on every press (cat pat /
    /// paw print / sound). Set by the keyboard controller;
    /// must stay cheap (layer animations only).
    static var onAnyKeyPress: ((QKKeyButton) -> Void)?

    let mainLabel = UILabel()
    /// Optional small sub-label (nine-grid letters / alt chars).
    let subLabel = UILabel()

    var onTap: (() -> Void)?
    var feedback: KeyFeedbackType = .letter
    var isDeleteRepeat = false
    var showsPressBackground = true

    private var repeatTimer: Timer?
    private var repeatDelayWork: DispatchWorkItem?
    private var restingBg: UIColor = .white

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        backgroundColor = .white
        layer.cornerRadius = 8.5
        layer.shadowColor = UIColor(hex: "#C7CCD4").cgColor
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowOpacity = 1
        layer.shadowRadius = 0.5

        mainLabel.textAlignment = .center
        mainLabel.font = UIFont.systemFont(ofSize: 22)
        mainLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(mainLabel)

        subLabel.textAlignment = .center
        subLabel.font = UIFont.systemFont(ofSize: 10.5)
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(subLabel)

        NSLayoutConstraint.activate([
            mainLabel.centerXAnchor.constraint(equalTo: centerXAnchor, constant: 2),
            mainLabel.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 1),
            subLabel.topAnchor.constraint(equalTo: topAnchor, constant: 3.5),
            subLabel.centerXAnchor.constraint(equalTo: centerXAnchor)
        ])
        subLabel.isHidden = true
    }

    func setTitle(_ text: String, fontSize: CGFloat? = nil) {
        mainLabel.text = text
        if let fontSize {
            mainLabel.font = UIFont.systemFont(ofSize: fontSize)
        }
    }

    /// Applies theme colors: white letter cap, gray function
    /// cap, pink action cap; text colors follow.
    func applyStyle(colors: CatKeyboardColors,
                    role: KeyRole,
                    darkMode: Bool) {
        switch role {
        case .letter:
            restingBg = colors.keyBg
            mainLabel.textColor = colors.keyText
            subLabel.textColor = colors.pinyinText.withAlphaComponent(0.63)
        case .function:
            restingBg = colors.fnKeyBg
            mainLabel.textColor = colors.fnKeyText
            subLabel.textColor = colors.pinyinText.withAlphaComponent(0.63)
        case .action:
            restingBg = colors.actionKeyBg
            mainLabel.textColor = colors.actionKeyText
        }
        backgroundColor = restingBg
        layer.shadowColor = colors.keyShadow.cgColor
        isOpaque = false
    }

    func setHighlighted(_ on: Bool) {
        let colors = CatSkinStore.shared.isDarkMode
            ? CatKeyboardThemes.dark : CatKeyboardThemes.light
        guard showsPressBackground else { return }
        // Role is inferred from the resting background.
        if backgroundColor == colors.actionKeyBg || restingBg == colors.actionKeyBg {
            backgroundColor = on ? colors.actionKeyPressedBg : restingBg
        } else if restingBg == colors.fnKeyBg {
            backgroundColor = on ? colors.fnKeyPressedBg : restingBg
        } else {
            backgroundColor = on ? colors.keyPressedBg : restingBg
        }
    }

    func setPressedStyle(on: Bool) {
        setHighlighted(on)
        transform = on
            ? CGAffineTransform(scaleX: 0.97, y: 0.97)
            : .identity
    }

    // MARK: touch handling

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        setPressedStyle(on: true)
        fire()
        if isDeleteRepeat {
            scheduleRepeat()
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        setPressedStyle(on: false)
        stopRepeat()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        setPressedStyle(on: false)
        stopRepeat()
    }

    private func fire() {
        QKKeyButton.onAnyKeyPress?(self)
        onTap?()
    }

    private func scheduleRepeat() {
        repeatDelayWork?.cancel()
        let first = DispatchWorkItem { [weak self] in
            self?.startRepeatTimer(interval: 0.07)
        }
        repeatDelayWork = first
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: first)
    }

    private func startRepeatTimer(interval: TimeInterval) {
        repeatTimer?.invalidate()
        let timer = Timer(timeInterval: interval,
                          target: self,
                          selector: #selector(repeatFired),
                          userInfo: nil,
                          repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        repeatTimer = timer
    }

    @objc private func repeatFired() {
        fire()
    }

    private func stopRepeat() {
        repeatDelayWork?.cancel()
        repeatTimer?.invalidate()
        repeatTimer = nil
    }

    enum KeyRole { case letter, function, action }
}
