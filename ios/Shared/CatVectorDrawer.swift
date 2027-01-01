import UIKit

/// 1:1 CoreGraphics port of CatVectorDrawer.kt.
/// Shared by CatOverlayView, the host App hero cat and the mini skin-picker cards.
final class CatVectorDrawer {

    func drawCatBodyAndFace(
        in ctx: CGContext,
        skin: CatSkin,
        cx: CGFloat,
        cy: CGFloat,
        scale: CGFloat,
        sitScale: CGFloat,
        expression: CatExpression,
        gazeX: CGFloat,
        gazeY: CGFloat,
        isDarkMode: Bool,
        isHappyTap: Bool = false
    ) {
        let s = scale
        let bottomY = cy + (12.2 + 4.0 * sitScale) * s
        let flareX = (15.2 + 2.4 * sitScale) * s

        // 1. Unified seamless bell-shaped cape silhouette
        let body = CGMutablePath()
        body.move(to: CGPoint(x: cx, y: cy - 12.8 * s))
        body.addQuadCurve(to: CGPoint(x: cx + 11.6 * s, y: cy - 21.6 * s),
                          control: CGPoint(x: cx + 5.2 * s, y: cy - 13.2 * s))
        body.addQuadCurve(to: CGPoint(x: cx + 14.0 * s, y: cy - 20.8 * s),
                          control: CGPoint(x: cx + 13.2 * s, y: cy - 23.0 * s))
        body.addCurve(to: CGPoint(x: cx + 18.2 * s, y: cy + 2.8 * s),
                      control1: CGPoint(x: cx + 15.2 * s, y: cy - 14.0 * s),
                      control2: CGPoint(x: cx + 18.6 * s, y: cy - 5.5 * s))
        body.addQuadCurve(to: CGPoint(x: cx + 14.6 * s, y: cy + 11.4 * s),
                          control: CGPoint(x: cx + 17.8 * s, y: cy + 8.8 * s))
        body.addLine(to: CGPoint(x: cx + flareX, y: bottomY))
        body.addLine(to: CGPoint(x: cx - flareX, y: bottomY))
        body.addLine(to: CGPoint(x: cx - 14.6 * s, y: cy + 11.4 * s))
        body.addQuadCurve(to: CGPoint(x: cx - 18.2 * s, y: cy + 2.8 * s),
                          control: CGPoint(x: cx - 17.8 * s, y: cy + 8.8 * s))
        body.addCurve(to: CGPoint(x: cx - 14.0 * s, y: cy - 20.8 * s),
                      control1: CGPoint(x: cx - 18.6 * s, y: cy - 5.5 * s),
                      control2: CGPoint(x: cx - 15.2 * s, y: cy - 14.0 * s))
        body.addQuadCurve(to: CGPoint(x: cx - 11.6 * s, y: cy - 21.6 * s),
                          control: CGPoint(x: cx - 13.2 * s, y: cy - 23.0 * s))
        body.addQuadCurve(to: CGPoint(x: cx, y: cy - 12.8 * s),
                          control: CGPoint(x: cx - 5.2 * s, y: cy - 13.2 * s))
        body.closeSubpath()

        // 2. Idle bean-feet underneath flat cape edge
        if sitScale > 0.05 {
            drawIdleBeanFeet(in: ctx, skin: skin, cx: cx, bottomY: bottomY,
                             s: s, sitScale: sitScale, isDarkMode: isDarkMode)
        }

        // 3. Base body fill
        ctx.setFillColor(skin.bodyColor.cgColor)
        ctx.addPath(body)
        ctx.fillPath()

        // 4. Breed-specific markings clipped cleanly inside body
        if skin != .black {
            ctx.saveGState()
            ctx.addPath(body)
            ctx.clip()
            drawBreedMarkings(in: ctx, skin: skin, cx: cx, cy: cy, s: s)
            ctx.restoreGState()
        }

        // 5. Crisp outline when needed
        if skin.needsLightOutline || isDarkMode {
            let outline = (skin == .black && isDarkMode) ? UIColor(hex: "#3D424F") : skin.outlineColor
            ctx.setStrokeColor(outline.cgColor)
            ctx.setLineWidth(1.15 * s)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.addPath(body)
            ctx.strokePath()
        }

        // 6. Eyes & expression
        drawEyes(in: ctx, skin: skin, cx: cx, cy: cy, s: s,
                 sitScale: sitScale, expression: expression,
                 gazeX: gazeX, gazeY: gazeY, isHappyTap: isHappyTap)

        // 7. Three delicate whiskers on each cheek
        ctx.setStrokeColor(skin.whiskerColor.cgColor)
        ctx.setLineWidth(1.05 * s)
        ctx.setLineCap(.round)
        let whiskers: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (-10.8, 6.8, -19.2, 7.2), (-10.8, 8.7, -19.8, 10.1), (-10.6, 10.5, -18.6, 13.0),
            ( 10.8, 6.8,  19.2, 7.2), ( 10.8, 8.7,  19.8, 10.1), ( 10.6, 10.5,  18.6, 13.0)
        ]
        for w in whiskers {
            ctx.move(to: CGPoint(x: cx + w.0 * s, y: cy + w.1 * s))
            ctx.addLine(to: CGPoint(x: cx + w.2 * s, y: cy + w.3 * s))
        }
        ctx.strokePath()

        // 8. Password Shy Mode: paws raised over eyes
        if expression == .passwordShy {
            let pw = 7.4 * s
            ctx.setLineCap(.round)
            if skin.needsLightOutline {
                ctx.setStrokeColor(skin.outlineColor.cgColor)
                ctx.setLineWidth(pw + 2.0 * s)
                drawShyPaws(in: ctx, cx: cx, cy: cy, s: s)
            }
            ctx.setLineWidth(pw)
            ctx.setStrokeColor(skin.leftPawColor.cgColor)
            ctx.move(to: CGPoint(x: cx - 11 * s, y: cy + 13 * s))
            ctx.addLine(to: CGPoint(x: cx - 6.8 * s, y: cy - 0.5 * s))
            ctx.strokePath()
            ctx.setStrokeColor(skin.rightPawColor.cgColor)
            ctx.move(to: CGPoint(x: cx + 11 * s, y: cy + 13 * s))
            ctx.addLine(to: CGPoint(x: cx + 6.8 * s, y: cy - 0.5 * s))
            ctx.strokePath()
        }
    }

    private func drawShyPaws(in ctx: CGContext, cx: CGFloat, cy: CGFloat, s: CGFloat) {
        ctx.move(to: CGPoint(x: cx - 11 * s, y: cy + 13 * s))
        ctx.addLine(to: CGPoint(x: cx - 6.8 * s, y: cy - 0.5 * s))
        ctx.move(to: CGPoint(x: cx + 11 * s, y: cy + 13 * s))
        ctx.addLine(to: CGPoint(x: cx + 6.8 * s, y: cy - 0.5 * s))
        ctx.strokePath()
    }

    private func drawIdleBeanFeet(
        in ctx: CGContext, skin: CatSkin, cx: CGFloat, bottomY: CGFloat,
        s: CGFloat, sitScale: CGFloat, isDarkMode: Bool
    ) {
        let ankleW = 3.0 * sitScale * s
        let footRx = 4.0 * sitScale * s
        let footRy = 4.6 * sitScale * s
        let footCenterY = bottomY + 4.2 * sitScale * s

        func drawOneFoot(_ fx: CGFloat, _ pawColor: UIColor) {
            if skin.needsLightOutline || isDarkMode {
                let outline = (skin == .black) ? UIColor(hex: "#3D424F") : skin.outlineColor
                let pad = 1.0 * s
                ctx.setFillColor(outline.cgColor)
                ctx.addEllipse(in: CGRect(x: fx - footRx - pad, y: footCenterY - footRy - pad,
                                          width: 2 * (footRx + pad), height: 2 * (footRy + pad)))
                ctx.fillPath()
            }
            ctx.setFillColor(pawColor.cgColor)
            ctx.fill(CGRect(x: fx - ankleW * 0.7, y: bottomY - 1.2 * s,
                            width: ankleW * 1.4, height: footCenterY - (bottomY - 1.2 * s)))
            ctx.addEllipse(in: CGRect(x: fx - footRx, y: footCenterY - footRy,
                                      width: 2 * footRx, height: 2 * footRy))
            ctx.fillPath()
        }

        drawOneFoot(cx - 8.6 * s, skin.leftPawColor)
        drawOneFoot(cx + 8.6 * s, skin.rightPawColor)
    }

    private func drawBreedMarkings(in ctx: CGContext, skin: CatSkin, cx: CGFloat, cy: CGFloat, s: CGFloat) {
        switch skin {
        case .orange:
            ctx.setFillColor(UIColor(hex: "#FFD2C2").cgColor)
            let leftEar = CGMutablePath()
            leftEar.move(to: CGPoint(x: cx - 12.2 * s, y: cy - 19.2 * s))
            leftEar.addLine(to: CGPoint(x: cx - 14.0 * s, y: cy - 12.2 * s))
            leftEar.addLine(to: CGPoint(x: cx - 7.6 * s, y: cy - 13.5 * s))
            leftEar.closeSubpath()
            ctx.addPath(leftEar)
            ctx.fillPath()

            let rightEar = CGMutablePath()
            rightEar.move(to: CGPoint(x: cx + 12.2 * s, y: cy - 19.2 * s))
            rightEar.addLine(to: CGPoint(x: cx + 14.0 * s, y: cy - 12.2 * s))
            rightEar.addLine(to: CGPoint(x: cx + 7.6 * s, y: cy - 13.5 * s))
            rightEar.closeSubpath()
            ctx.addPath(rightEar)
            ctx.fillPath()

            ctx.setStrokeColor(UIColor(hex: "#C96A18").cgColor)
            ctx.setLineWidth(2.0 * s)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: cx, y: cy - 13.5 * s))
            ctx.addLine(to: CGPoint(x: cx, y: cy - 8.2 * s))
            ctx.move(to: CGPoint(x: cx - 3.6 * s, y: cy - 13.2 * s))
            ctx.addLine(to: CGPoint(x: cx - 2.8 * s, y: cy - 8.8 * s))
            ctx.move(to: CGPoint(x: cx + 3.6 * s, y: cy - 13.2 * s))
            ctx.addLine(to: CGPoint(x: cx + 2.8 * s, y: cy - 8.8 * s))
            ctx.strokePath()

            ctx.setFillColor(UIColor(hex: "#FFF0D8").cgColor)
            ctx.addEllipse(in: CGRect(x: cx - 9.5 * s, y: cy + 6.0 * s,
                                      width: 19.0 * s, height: 11.5 * s))
            ctx.fillPath()

        case .calico:
            ctx.setFillColor(UIColor(hex: "#F08C3A").cgColor)
            ctx.addEllipse(in: CGRect(x: cx - 23 * s, y: cy - 25 * s,
                                      width: 25.5 * s, height: 21.0 * s))
            ctx.fillPath()

            ctx.setFillColor(UIColor(hex: "#26282E").cgColor)
            ctx.addEllipse(in: CGRect(x: cx + 3.0 * s, y: cy - 25 * s,
                                      width: 21.0 * s, height: 28.5 * s))
            ctx.fillPath()

            ctx.setFillColor(UIColor(hex: "#F08C3A").cgColor)
            ctx.addArc(center: CGPoint(x: cx + 13.5 * s, y: cy + 12.5 * s), radius: 6.5 * s,
                       startAngle: 0, endAngle: 2 * .pi, clockwise: false)
            ctx.fillPath()

            ctx.setFillColor(UIColor(hex: "#F68DA7").withAlphaComponent(115.0 / 255.0).cgColor)
            ctx.addEllipse(in: CGRect(x: cx - 13.5 * s, y: cy + 4.6 * s,
                                      width: 5.5 * s, height: 2.8 * s))
            ctx.addEllipse(in: CGRect(x: cx + 8.0 * s, y: cy + 4.6 * s,
                                      width: 5.5 * s, height: 2.8 * s))
            ctx.fillPath()

        case .siamese:
            ctx.setFillColor(UIColor(hex: "#473025").cgColor)
            ctx.addEllipse(in: CGRect(x: cx - 22 * s, y: cy - 26 * s,
                                      width: 19.0 * s, height: 16.5 * s))
            ctx.addEllipse(in: CGRect(x: cx + 3.0 * s, y: cy - 26 * s,
                                      width: 19.0 * s, height: 16.5 * s))
            ctx.fillPath()

            ctx.setFillColor(UIColor(hex: "#4A3226").cgColor)
            ctx.addEllipse(in: CGRect(x: cx - 14.0 * s, y: cy - 8.0 * s,
                                      width: 28.0 * s, height: 18.5 * s))
            ctx.fillPath()

        case .black:
            break
        }
    }

    private func drawEyes(
        in ctx: CGContext, skin: CatSkin, cx: CGFloat, cy: CGFloat, s: CGFloat,
        sitScale: CGFloat, expression: CatExpression,
        gazeX: CGFloat, gazeY: CGFloat, isHappyTap: Bool
    ) {
        let eyeOffsetX = 6.8 * s
        let eyeY = cy - 1.0 * s
        let eyeRx = 5.15 * s
        let eyeRy = 5.65 * s
        let pupilRx = 2.05 * s
        let pupilRy = 3.45 * s
        let leftEx = cx - eyeOffsetX
        let rightEx = cx + eyeOffsetX

        ctx.setFillColor(skin.eyeWhiteColor.cgColor)
        ctx.setStrokeColor(skin.blinkLidColor.cgColor)
        ctx.setLineWidth(1.45 * s)
        ctx.setLineCap(.round)

        let needEyeOutline = (skin == .calico || skin == .orange)

        if isHappyTap {
            ctx.setStrokeColor(skin.blinkLidColor.cgColor)
            ctx.setLineWidth(1.45 * s)
            ctx.move(to: CGPoint(x: leftEx - 4.2 * s, y: eyeY + 1.5 * s))
            ctx.addLine(to: CGPoint(x: leftEx, y: eyeY - 2.8 * s))
            ctx.addLine(to: CGPoint(x: leftEx + 4.2 * s, y: eyeY + 1.5 * s))
            ctx.move(to: CGPoint(x: rightEx - 4.2 * s, y: eyeY + 1.5 * s))
            ctx.addLine(to: CGPoint(x: rightEx, y: eyeY - 2.8 * s))
            ctx.addLine(to: CGPoint(x: rightEx + 4.2 * s, y: eyeY + 1.5 * s))
            ctx.strokePath()
            ctx.setFillColor(UIColor(hex: "#F68DA7").withAlphaComponent(180.0 / 255.0).cgColor)
            ctx.addEllipse(in: CGRect(x: leftEx - 7 * s, y: eyeY + 4.2 * s, width: 6.5 * s, height: 3.4 * s))
            ctx.addEllipse(in: CGRect(x: rightEx + 0.5 * s, y: eyeY + 4.2 * s, width: 6.5 * s, height: 3.4 * s))
            ctx.fillPath()
            return
        }

        switch expression {
        case .blink:
            ctx.setStrokeColor(skin.blinkLidColor.cgColor)
            ctx.setLineWidth(1.45 * s)
            ctx.move(to: CGPoint(x: leftEx - 4.5 * s, y: eyeY - 1.4 * s))
            ctx.addLine(to: CGPoint(x: leftEx + 4.0 * s, y: eyeY + 1.0 * s))
            ctx.move(to: CGPoint(x: rightEx + 4.5 * s, y: eyeY - 1.4 * s))
            ctx.addLine(to: CGPoint(x: rightEx - 4.0 * s, y: eyeY + 1.0 * s))
            ctx.strokePath()

        case .angryDelete:
            for ex in [leftEx, rightEx] {
                let r = CGRect(x: ex - eyeRx, y: eyeY - eyeRy, width: 2 * eyeRx, height: 2 * eyeRy)
                ctx.setFillColor(skin.eyeWhiteColor.cgColor)
                ctx.addEllipse(in: r)
                ctx.fillPath()
                if needEyeOutline {
                    ctx.setStrokeColor(skin.outlineColor.cgColor)
                    ctx.setLineWidth(0.9 * s)
                    ctx.addEllipse(in: r)
                    ctx.strokePath()
                }
            }
            ctx.setFillColor(skin.pupilColor.cgColor)
            ctx.addEllipse(in: CGRect(x: leftEx + 0.4 * s - pupilRx, y: eyeY + 0.9 * s - pupilRy * 0.85,
                                      width: 2 * pupilRx, height: 2 * pupilRy * 0.85))
            ctx.addEllipse(in: CGRect(x: rightEx - 0.4 * s - pupilRx, y: eyeY + 0.9 * s - pupilRy * 0.85,
                                      width: 2 * pupilRx, height: 2 * pupilRy * 0.85))
            ctx.fillPath()

            let lid = (skin == .siamese) ? UIColor(hex: "#4A3226") : skin.bodyColor
            ctx.setFillColor(lid.cgColor)
            let leftLid = CGMutablePath()
            leftLid.move(to: CGPoint(x: leftEx - eyeRx - 1.5 * s, y: eyeY - eyeRy - 1.5 * s))
            leftLid.addLine(to: CGPoint(x: cx, y: eyeY - eyeRy - 1.5 * s))
            leftLid.addLine(to: CGPoint(x: cx, y: eyeY + 1.2 * s))
            leftLid.addLine(to: CGPoint(x: leftEx - eyeRx - 1.5 * s, y: eyeY - 2.4 * s))
            leftLid.closeSubpath()

            let rightLid = CGMutablePath()
            rightLid.move(to: CGPoint(x: rightEx + eyeRx + 1.5 * s, y: eyeY - eyeRy - 1.5 * s))
            rightLid.addLine(to: CGPoint(x: cx, y: eyeY - eyeRy - 1.5 * s))
            rightLid.addLine(to: CGPoint(x: cx, y: eyeY + 1.2 * s))
            rightLid.addLine(to: CGPoint(x: rightEx + eyeRx + 1.5 * s, y: eyeY - 2.4 * s))
            rightLid.closeSubpath()
            ctx.addPath(leftLid)
            ctx.addPath(rightLid)
            ctx.fillPath()

            if needEyeOutline {
                ctx.setStrokeColor(skin.outlineColor.cgColor)
                ctx.setLineWidth(1.3 * s)
                ctx.move(to: CGPoint(x: leftEx - eyeRx, y: eyeY - 2.1 * s))
                ctx.addLine(to: CGPoint(x: cx - 0.5 * s, y: eyeY + 1.1 * s))
                ctx.move(to: CGPoint(x: rightEx + eyeRx, y: eyeY - 2.1 * s))
                ctx.addLine(to: CGPoint(x: cx + 0.5 * s, y: eyeY + 1.1 * s))
                ctx.strokePath()
            }

        case .normal, .passwordShy:
            for (ex, angle) in [(leftEx, -6.0), (rightEx, 6.0)] {
                ctx.saveGState()
                ctx.translateBy(x: ex, y: eyeY)
                ctx.rotate(by: CGFloat(angle) * .pi / 180.0)
                ctx.setFillColor(skin.eyeWhiteColor.cgColor)
                ctx.addEllipse(in: CGRect(x: -eyeRx, y: -eyeRy, width: 2 * eyeRx, height: 2 * eyeRy))
                ctx.fillPath()
                if needEyeOutline {
                    ctx.setStrokeColor(skin.outlineColor.cgColor)
                    ctx.setLineWidth(0.9 * s)
                    ctx.addEllipse(in: CGRect(x: -eyeRx, y: -eyeRy, width: 2 * eyeRx, height: 2 * eyeRy))
                    ctx.strokePath()
                }
                ctx.restoreGState()
            }

            let gx = gazeX * 2.0 * s
            let gy = gazeY * 1.6 * s
            let idleInward = sitScale > 0.5 ? 0.55 * s : 0
            let lpx = leftEx + idleInward + gx
            let lpy = eyeY + 0.4 * s + gy
            let rpx = rightEx - idleInward + gx
            let rpy = eyeY + 0.4 * s + gy

            ctx.setFillColor(skin.pupilColor.cgColor)
            ctx.addEllipse(in: CGRect(x: lpx - pupilRx, y: lpy - pupilRy, width: 2 * pupilRx, height: 2 * pupilRy))
            ctx.addEllipse(in: CGRect(x: rpx - pupilRx, y: rpy - pupilRy, width: 2 * pupilRx, height: 2 * pupilRy))
            ctx.fillPath()

            if skin == .siamese {
                ctx.setFillColor(UIColor.white.cgColor)
                ctx.addArc(center: CGPoint(x: lpx - 0.6 * s, y: lpy - 1.1 * s), radius: 0.75 * s,
                           startAngle: 0, endAngle: 2 * .pi, clockwise: false)
                ctx.addArc(center: CGPoint(x: rpx - 0.6 * s, y: rpy - 1.1 * s), radius: 0.75 * s,
                           startAngle: 0, endAngle: 2 * .pi, clockwise: false)
                ctx.fillPath()
            }
        }
    }
}
