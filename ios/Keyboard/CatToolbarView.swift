import UIKit

/// CoreGraphics port of ToolbarIconView from CatKeyboardContainer.kt.
final class ToolbarIconView: UIView {

    enum IconType {
        case settings, keyboard, catSkin, smile, sound, hideKb, back
    }

    var iconType: IconType
    var iconColor: UIColor = UIColor(hex: "#2C2F36") { didSet { setNeedsDisplay() } }
    var pillColor: UIColor? = nil { didSet { setNeedsDisplay() } }
    /// WeChat-style round button plate behind the glyph (nil = bare glyph).
    var circleColor: UIColor? = nil { didSet { setNeedsDisplay() } }
    var isMuted: Bool = false { didSet { setNeedsDisplay() } }
    var isNineGridBadge: Bool = false { didSet { setNeedsDisplay() } }
    var onTap: (() -> Void)?

    init(type: IconType) {
        self.iconType = type
        super.init(frame: .zero)
        backgroundColor = .clear
        isUserInteractionEnabled = true
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap)))
    }

    required init?(coder: NSCoder) {
        self.iconType = .settings
        super.init(coder: coder)
        backgroundColor = .clear
        isUserInteractionEnabled = true
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap)))
    }

    @objc private func handleTap() { onTap?() }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let cx = bounds.midX, cy = bounds.midY

        if let circle = circleColor {
            let r: CGFloat = min(18, min(bounds.width, bounds.height) / 2)
            ctx.setFillColor(circle.cgColor)
            ctx.addEllipse(in: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))
            ctx.fillPath()
        }

        if let pill = pillColor {
            ctx.setFillColor(pill.cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: cx - 17.5, y: cy - 13.5, width: 35, height: 27),
                               cornerWidth: 13.5, cornerHeight: 13.5, transform: nil))
            ctx.fillPath()
        }

        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(1.4)
        ctx.setStrokeColor(iconColor.cgColor)
        ctx.setFillColor(iconColor.cgColor)

        switch iconType {
        case .settings:
            let teeth = 6, outerR: CGFloat = 7.8, innerR: CGFloat = 5.5
            let step = (2.0 * .pi) / Double(teeth * 4)
            let path = CGMutablePath()
            for i in 0..<(teeth * 4) {
                let phase = i % 4
                let r = (phase == 0 || phase == 1) ? outerR : innerR
                let angle = Double(i) * step - .pi / 2
                let x = cx + CGFloat(cos(angle)) * r
                let y = cy + CGFloat(sin(angle)) * r
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            path.closeSubpath()
            ctx.addPath(path)
            ctx.strokePath()
            ctx.addArc(center: CGPoint(x: cx, y: cy), radius: 2.4, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
            ctx.strokePath()

        case .keyboard:
            if isNineGridBadge {
                ctx.addPath(CGPath(roundedRect: CGRect(x: cx - 7.2, y: cy - 6.4, width: 14.4, height: 12.8),
                                   cornerWidth: 2.2, cornerHeight: 2.2, transform: nil))
                ctx.strokePath()
                for r in -1...1 {
                    for c in -1...1 {
                        ctx.addArc(center: CGPoint(x: cx + CGFloat(c) * 3.4, y: cy + CGFloat(r) * 3.1),
                                   radius: 0.95, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
                    }
                }
                ctx.fillPath()
            } else {
                ctx.addPath(CGPath(roundedRect: CGRect(x: cx - 8.5, y: cy - 5.5, width: 17, height: 11),
                                   cornerWidth: 2, cornerHeight: 2, transform: nil))
                ctx.strokePath()
                for i in -2...2 {
                    ctx.addArc(center: CGPoint(x: cx + CGFloat(i) * 2.7, y: cy - 1.8),
                               radius: 0.75, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
                }
                ctx.fillPath()
                ctx.move(to: CGPoint(x: cx - 4.5, y: cy + 2.3))
                ctx.addLine(to: CGPoint(x: cx + 4.5, y: cy + 2.3))
                ctx.strokePath()
            }

        case .catSkin:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: cx - 6.8, y: cy - 1.5))
            p.addLine(to: CGPoint(x: cx - 5.8, y: cy - 7.6))
            p.addLine(to: CGPoint(x: cx - 1.8, y: cy - 4.5))
            p.addLine(to: CGPoint(x: cx + 1.8, y: cy - 4.5))
            p.addLine(to: CGPoint(x: cx + 5.8, y: cy - 7.6))
            p.addLine(to: CGPoint(x: cx + 6.8, y: cy - 1.5))
            p.addQuadCurve(to: CGPoint(x: cx, y: cy + 6.6), control: CGPoint(x: cx + 7.6, y: cy + 6.5))
            p.addQuadCurve(to: CGPoint(x: cx - 6.8, y: cy - 1.5), control: CGPoint(x: cx - 7.6, y: cy + 6.5))
            p.closeSubpath()
            ctx.addPath(p)
            ctx.strokePath()
            for dx in [-2.4, 2.4] {
                ctx.addArc(center: CGPoint(x: cx + dx, y: cy + 0.5), radius: 1.0,
                           startAngle: 0, endAngle: 2 * .pi, clockwise: false)
            }
            ctx.fillPath()

        case .smile:
            ctx.addArc(center: CGPoint(x: cx, y: cy), radius: 7.6, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
            ctx.strokePath()
            for dx in [-2.6, 2.6] {
                ctx.addArc(center: CGPoint(x: cx + dx, y: cy - 1.6), radius: 1.0,
                           startAngle: 0, endAngle: 2 * .pi, clockwise: false)
            }
            ctx.fillPath()
            ctx.addArc(center: CGPoint(x: cx, y: cy + 1.1), radius: 3.8,
                       startAngle: 20 * .pi / 180, endAngle: 160 * .pi / 180, clockwise: false)
            ctx.strokePath()

        case .sound:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: cx - 6.5, y: cy - 2.4))
            p.addLine(to: CGPoint(x: cx - 3.2, y: cy - 2.4))
            p.addLine(to: CGPoint(x: cx + 0.8, y: cy - 6.0))
            p.addLine(to: CGPoint(x: cx + 0.8, y: cy + 6.0))
            p.addLine(to: CGPoint(x: cx - 3.2, y: cy + 2.4))
            p.addLine(to: CGPoint(x: cx - 6.5, y: cy + 2.4))
            p.closeSubpath()
            ctx.addPath(p)
            ctx.strokePath()
            if isMuted {
                ctx.move(to: CGPoint(x: cx + 3.2, y: cy - 2.6))
                ctx.addLine(to: CGPoint(x: cx + 7.6, y: cy + 2.6))
                ctx.move(to: CGPoint(x: cx + 7.6, y: cy - 2.6))
                ctx.addLine(to: CGPoint(x: cx + 3.2, y: cy + 2.6))
                ctx.strokePath()
            } else {
                ctx.addArc(center: CGPoint(x: cx - 1.0, y: cy), radius: 4.2,
                           startAngle: -45 * .pi / 180, endAngle: 45 * .pi / 180, clockwise: false)
                ctx.addArc(center: CGPoint(x: cx - 1.5, y: cy), radius: 6.8,
                           startAngle: -45 * .pi / 180, endAngle: 45 * .pi / 180, clockwise: false)
                ctx.strokePath()
            }

        case .hideKb:
            ctx.addPath(CGPath(roundedRect: CGRect(x: cx - 7.5, y: cy - 6.5, width: 15, height: 8.7),
                               cornerWidth: 1.8, cornerHeight: 1.8, transform: nil))
            ctx.strokePath()
            ctx.move(to: CGPoint(x: cx - 3.8, y: cy - 2.2))
            ctx.addLine(to: CGPoint(x: cx + 3.8, y: cy - 2.2))
            ctx.move(to: CGPoint(x: cx - 3.2, y: cy + 5.0))
            ctx.addLine(to: CGPoint(x: cx, y: cy + 7.8))
            ctx.addLine(to: CGPoint(x: cx + 3.2, y: cy + 5.0))
            ctx.strokePath()

        case .back:
            ctx.move(to: CGPoint(x: cx + 6.5, y: cy))
            ctx.addLine(to: CGPoint(x: cx - 6.5, y: cy))
            ctx.move(to: CGPoint(x: cx - 1.0, y: cy - 5.6))
            ctx.addLine(to: CGPoint(x: cx - 6.8, y: cy))
            ctx.addLine(to: CGPoint(x: cx - 1.0, y: cy + 5.6))
            ctx.strokePath()
        }
    }
}
