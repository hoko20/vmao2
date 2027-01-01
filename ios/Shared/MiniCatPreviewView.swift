import UIKit

/// Shared live vector mini-preview of any CatSkin breed, used by both the host App and the keyboard panel.
final class MiniCatPreviewView: UIView {
    private let skin: CatSkin
    private let isDarkMode: Bool
    private let drawer = CatVectorDrawer()

    init(skin: CatSkin, isDarkMode: Bool) {
        self.skin = skin
        self.isDarkMode = isDarkMode
        super.init(frame: .zero)
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        drawer.drawCatBodyAndFace(in: ctx, skin: skin,
                                  cx: bounds.width * 0.5, cy: bounds.height * 0.50,
                                  scale: 0.85, sitScale: 1, expression: .normal,
                                  gazeX: 0, gazeY: 0, isDarkMode: isDarkMode)
    }
}
