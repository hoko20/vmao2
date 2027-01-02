import UIKit

/// WeChat-style 54pt top bar in the quanpin-keyboard
/// structure, with maobao toolbar semantics:
/// - toolbar mode: [布局][皮肤][表情][设置] | cat space | [声音][收起]
/// - candidate mode: pinyin preview + scrollable candidates + hide
protocol QKTopBarDelegate: AnyObject {
    func topBar(_ bar: QKTopBar, didTap slot: QKTopBar.Slot)
    func topBar(_ bar: QKTopBar, didSelectCandidateAt index: Int)
    func topBarDidRequestHide(_ bar: QKTopBar)
}

final class QKTopBar: UIView {

    enum Slot { case layouts, cats, emoji, settings, sound, hide }

    weak var delegate: QKTopBarDelegate?

    private let colors = CatSkinStore.shared.isDarkMode
        ? CatKeyboardThemes.dark : CatKeyboardThemes.light
    private let height: CGFloat = 54

    // toolbar row
    private let toolbarRow = UIView()
    private var icons: [Slot: ToolbarIconView] = [:]

    // candidate row
    private let candidateRow = UIView()
    private let previewLabel = UILabel()
    private let candidateScroll = UIScrollView()
    private let candidateStack = UIStackView()
    private let candidateHide = UIButton(type: .system)
    private var candidateWidths: [CGFloat] = []

    var isCandidateMode = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        backgroundColor = colors.background

        addSubview(toolbarRow)
        addSubview(candidateRow)

        // Toolbar: left cluster + cat slot + right cluster laid
        // out in layoutSubviews (cat sits between them via the
        // overlay, so we only reserve the slot).
        let slotIcons: [(Slot, ToolbarIconView.IconType)] = [
            (.layouts, .keyboard),
            (.cats, .catSkin),
            (.emoji, .smile),
            (.settings, .settings),
            (.sound, .sound),
            (.hide, .hideKb)
        ]
        for (slot, icon) in slotIcons {
            let view = ToolbarIconView(type: icon)
            view.iconColor = colors.toolbarIcon
            view.onTap = { [weak self] in
                guard let self else { return }
                self.delegate?.topBar(self, didTap: slot)
            }
            toolbarRow.addSubview(view)
            icons[slot] = view
        }
        syncSoundIcon()

        // Candidate row
        previewLabel.font = UIFont.systemFont(ofSize: 13)
        previewLabel.textColor = colors.pinyinText.withAlphaComponent(0.85)
        previewLabel.translatesAutoresizingMaskIntoConstraints = false
        candidateRow.addSubview(previewLabel)

        candidateScroll.showsHorizontalScrollIndicator = false
        candidateScroll.translatesAutoresizingMaskIntoConstraints = false
        candidateRow.addSubview(candidateScroll)

        candidateStack.axis = .horizontal
        candidateStack.spacing = 8
        candidateStack.alignment = .center
        candidateScroll.addSubview(candidateStack)

        candidateHide.setTitle("⌄", for: .normal)
        candidateHide.titleLabel?.font = UIFont.systemFont(ofSize: 17, weight: .medium)
        candidateHide.tintColor = colors.toolbarIcon
        candidateHide.translatesAutoresizingMaskIntoConstraints = false
        candidateHide.addTarget(self, action: #selector(hideCandidatesTapped), for: .touchUpInside)
        candidateRow.addSubview(candidateHide)

        NSLayoutConstraint.activate([
            previewLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            previewLabel.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            previewLabel.heightAnchor.constraint(equalToConstant: 16),

            candidateScroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            candidateScroll.topAnchor.constraint(equalTo: topAnchor, constant: 19),
            candidateScroll.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),

            candidateHide.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            candidateHide.centerYAnchor.constraint(equalTo: candidateScroll.centerYAnchor),
            candidateHide.widthAnchor.constraint(equalToConstant: 30),
            candidateHide.heightAnchor.constraint(equalToConstant: 32)
        ])
        candidateScroll.trailingAnchor.constraint(
            equalTo: candidateHide.leadingAnchor, constant: -2).isActive = true

        candidateRow.isHidden = true
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Rows must fill the bar: a zero-frame row would render its
        // icons (no clipping) but hit-testing stops at its empty
        // bounds, making every toolbar / candidate tap dead.
        toolbarRow.frame = bounds
        candidateRow.frame = bounds
        let w = bounds.width
        let iconW: CGFloat = 40
        let iconH: CGFloat = 38
        let y = (height - iconH) / 2 + 2

        // Left cluster: layouts / cats / emoji / settings
        let leftSlots: [Slot] = [.layouts, .cats, .emoji, .settings]
        for (idx, slot) in leftSlots.enumerated() {
            icons[slot]?.frame = CGRect(x: 4 + CGFloat(idx) * iconW,
                                        y: y, width: iconW, height: iconH)
        }
        // Right cluster: sound / hide
        icons[.sound]?.frame = CGRect(x: w - 2 * iconW - 4,
                                      y: y, width: iconW, height: iconH)
        icons[.hide]?.frame = CGRect(x: w - iconW - 4,
                                     y: y, width: iconW, height: iconH)
    }

    // MARK: modes

    func showCandidates(_ composing: String, _ candidates: [QKCandidateView.Item]) {
        isCandidateMode = true
        toolbarRow.isHidden = true
        candidateRow.isHidden = false
        previewLabel.text = composing.isEmpty ? " " : composing

        candidateStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        candidateWidths.removeAll()
        for (idx, item) in candidates.enumerated() {
            let btn = QKCandidateView(item: item, index: idx, colors: colors)
            btn.onTapped = { [weak self] in
                guard let self else { return }
                self.delegate?.topBar(self, didSelectCandidateAt: idx)
            }
            let width = min(max(38, CGFloat(item.text.count) * 19 + 18), 132)
            candidateWidths.append(width)
            btn.translatesAutoresizingMaskIntoConstraints = false
            btn.widthAnchor.constraint(equalToConstant: width).isActive = true
            btn.heightAnchor.constraint(equalToConstant: 32).isActive = true
            candidateStack.addArrangedSubview(btn)
        }
        layoutCandidateContent()
        candidateScroll.contentOffset = .zero
    }

    func showToolbar() {
        isCandidateMode = false
        candidateStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        candidateWidths.removeAll()
        previewLabel.text = " "
        toolbarRow.isHidden = false
        candidateRow.isHidden = true
    }

    private func layoutCandidateContent() {
        let stackW = candidateWidths.reduce(0, +) +
            CGFloat(max(0, candidateWidths.count - 1)) * candidateStack.spacing
        candidateStack.frame = CGRect(x: 0, y: 0,
                                      width: max(candidateScroll.bounds.width, stackW),
                                      height: 32)
        candidateScroll.contentSize = CGSize(
            width: max(candidateScroll.bounds.width, stackW), height: 32)
    }

    func syncSoundIcon() {
        icons[.sound]?.isMuted = !CatSkinStore.shared.isSoundEnabled
    }

    @objc private func hideCandidatesTapped() {
        delegate?.topBarDidRequestHide(self)
    }
}

/// Single candidate pill (first candidate gets the pink bg).
final class QKCandidateView: UIControl {
    struct Item {
        let text: String
        let isEmoji: Bool
    }

    let item: Item
    var onTapped: (() -> Void)?

    init(item: Item, index: Int, colors: CatKeyboardColors) {
        self.item = item
        super.init(frame: .zero)
        backgroundColor = index == 0 ? colors.firstCandidateBg : .clear
        layer.cornerRadius = 8
        let label = UILabel()
        label.text = item.text
        label.font = UIFont.systemFont(ofSize: index == 0 ? 17.5 : 16.5)
        label.textColor = index == 0 ? colors.firstCandidateText : colors.candidateText
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        // Make sure the whole pill is tappable, not only the label.
        isEnabled = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        alpha = 0.6
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        alpha = 1
        onTapped?()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        alpha = 1
    }
}
