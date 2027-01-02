import UIKit

/// Weak trampoline so CADisplayLink does not retain CatOverlayView. Without it the link and
/// the view keep each other alive after the keyboard is dismissed.
final class DisplayLinkProxy: NSObject {
    weak var target: CatOverlayView?

    @objc func tick(_ link: CADisplayLink) {
        target?.handleTick(link)
    }
}

/// 1:1 CoreGraphics + CADisplayLink port of CatOverlayView.kt.
/// Dual-paw 38ms strike / 120ms quadratic Bezier whip retraction, gaze tracking,
/// pooled paw-print particles, sweat drops, combo popups and idle blink.
final class CatOverlayView: UIView {

    private var catCenterX: CGFloat = 0
    private var catCenterY: CGFloat = 0
    private var catCenterXOverride: CGFloat? = nil
    private var headerHeightPt: CGFloat = 52
    private var catScale: CGFloat = 0.92

    // Kept in Float space because every paw/particle model stores Float (1:1 with the Kotlin
    // Float math); converted to CGFloat only at CoreGraphics call sites.
    private let headRadiusX: Float = 18.5
    private let pawStrokeWidth: Float = 6.8
    private let shoulderOffsetX: Float = 8.8
    private let shoulderOffsetY: Float = 11.5
    private let hangPawLength: Float = 27.5

    private var skin: CatSkin = .black
    private var posture: CatPosture = .idleSit
    private var postureBlend: Float = 0
    private var expression: CatExpression = .normal
    private var isPasswordMode: Bool = false
    private var isDarkMode: Bool = false

    private let drawer = CatVectorDrawer()

    private var lastKeyDownTimeMs: Double = 0
    private var lastDeleteTimeMs: Double = 0
    private var blinkEndTimeMs: Double = 0
    private var recentTapTimes: [Double] = []
    private var comboCount: Int = 0
    private var lastComboTapMs: Double = 0
    private var lastSweatSpawnMs: Double = 0
    private var sweatSideToggle: Int = -1

    private var gazeTargetX: Float = 0
    private var gazeTargetY: Float = 0
    private var gazeCurrentX: Float = 0
    private var gazeCurrentY: Float = 0

    private let leftPaw = PawState(isRight: false)
    private let rightPaw = PawState(isRight: true)

    // Zero-GC-like fixed object pools
    private let pawParticles = (0..<40).map { _ in PawPrintParticle() }
    private let sweatDrops = (0..<6).map { _ in SweatDrop() }
    private let comboPopup = ComboPopup()

    private var displayLink: CADisplayLink?
    private var linkProxy: DisplayLinkProxy?
    private var lastFrameTime: CFTimeInterval = 0
    private var blinkTimer: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        isOpaque = false
    }

    deinit {
        stopLoop()
        blinkTimer?.invalidate()
    }

    private var nowMs: Double { ProcessInfo.processInfo.systemUptime * 1000.0 }

    override func layoutSubviews() {
        super.layoutSubviews()
        catCenterX = catCenterXOverride ?? bounds.width * 0.5
        updateCatAnchor()
        setNeedsDisplay()
    }

    /// Anchors the cat so its idle bean-feet rest just above the top edge of the key area.
    /// Previously it floated at `headerHeight * 0.54`, which left it visibly detached from the
    /// toolbar row and let the hanging paws spill onto the keycaps.
    private func updateCatAnchor() {
        catCenterY = headerHeightPt - 2 - 25 * catScale
        resetPawRestPositions()
    }

    /// Places the cat under the toolbar's free slot (between the logo and the right-hand tools).
    func setCatCenterX(_ x: CGFloat) {
        if let old = catCenterXOverride, abs(old - x) < 0.5 {
            catCenterX = x
            return
        }
        catCenterXOverride = x
        catCenterX = x
        resetPawRestPositions()
        setNeedsDisplay()
    }

    func setHeaderHeight(_ height: CGFloat) {
        guard abs(headerHeightPt - height) > 0.5 else { return }
        headerHeightPt = height
        updateCatAnchor()
        setNeedsDisplay()
    }

    func setCatScale(_ scale: CGFloat) {
        guard abs(catScale - scale) > 0.01 else { return }
        catScale = scale
        updateCatAnchor()
        setNeedsDisplay()
    }

    func setSkin(_ newSkin: CatSkin) {
        guard skin != newSkin else { return }
        skin = newSkin
        setNeedsDisplay()
    }

    func getSkin() -> CatSkin { skin }

    func setDarkMode(_ dark: Bool) {
        guard isDarkMode != dark else { return }
        isDarkMode = dark
        setNeedsDisplay()
    }

    /// Manual privacy mode: covers eyes with both paws and suppresses all paw strikes/prints.
    func setPasswordMode(_ enabled: Bool) {
        guard isPasswordMode != enabled else { return }
        isPasswordMode = enabled
        if enabled {
            expression = .passwordShy
            leftPaw.reset()
            rightPaw.reset()
            pawParticles.forEach { $0.active = false }
            sweatDrops.forEach { $0.active = false }
            comboPopup.active = false
            comboCount = 0
            stopLoop()
        } else {
            expression = .normal
            scheduleNextIdleBlink()
        }
        setNeedsDisplay()
    }

    func onWindowVisibilityChanged(visible: Bool) {
        if visible {
            scheduleNextIdleBlink()
        } else {
            stopLoop()
            blinkTimer?.invalidate()
            leftPaw.reset()
            rightPaw.reset()
            posture = .idleSit
            postureBlend = 0
            if !isPasswordMode { expression = .normal }
        }
    }

    /// Coordinates are in this overlay's local space (key center + bodyStack origin).
    func onKeyStrike(keyX: Float, keyY: Float, type: KeyFeedbackType) {
        guard bounds.width > 0, bounds.height > 0 else { return }
        if isPasswordMode { return }

        let now = nowMs
        lastKeyDownTimeMs = now
        posture = .activeHang

        recentTapTimes.append(now)
        while let first = recentTapTimes.first, now - first > 1400 { recentTapTimes.removeFirst() }

        if now - lastComboTapMs > 2400 { comboCount = 1 } else { comboCount += 1 }
        lastComboTapMs = now

        if comboCount == 30 || comboCount == 50 || comboCount == 100 || (comboCount > 100 && comboCount % 50 == 0) {
            triggerComboPopup(comboCount)
        }

        if type == .delete {
            lastDeleteTimeMs = now
            expression = .angryDelete
        } else if now - lastDeleteTimeMs > 220 {
            expression = .normal
        }

        let dx = keyX - Float(catCenterX)
        let dy = keyY - Float(catCenterY)
        let dist = max(Float(1), (dx * dx + dy * dy).squareRoot())
        gazeTargetX = max(-1, min(1, dx / dist))
        gazeTargetY = max(-0.4, min(1, dy / dist))

        let preferRight = (type == .delete || type == .action || keyX > Float(catCenterX) - 12)
        let rightFree = !rightPaw.isBusy
        let leftFree = !leftPaw.isBusy
        let chosenPaw: PawState
        if preferRight {
            chosenPaw = rightFree ? rightPaw : (leftFree ? leftPaw : rightPaw)
        } else {
            chosenPaw = leftFree ? leftPaw : (rightFree ? rightPaw : leftPaw)
        }
        let anchorX = Float(catCenterX) + (chosenPaw.isRight ? shoulderOffsetX : -shoulderOffsetX)
        chosenPaw.strike(tx: keyX, ty: keyY, anchorX: anchorX)

        if type == .letter || type == .space { spawnPawPrints(keyX, keyY) }
        if type != .delete && recentTapTimes.count >= 5 && now - lastSweatSpawnMs > 220 {
            spawnSweatDrop()
            lastSweatSpawnMs = now
        }
        startLoopIfNeeded()
    }

    /// Fired at combo milestones (30/50/100/…): the controller plays
    /// the cat purr easter egg.
    var onComboMilestone: (() -> Void)?

    private func triggerComboPopup(_ count: Int) {
        onComboMilestone?()
        comboPopup.active = true
        comboPopup.text = "×\(count)"
        comboPopup.echoText = count == 30 ? "×100" : "×\(count)"
        comboPopup.ageMs = 0
    }

    private func spawnPawPrints(_ cx: Float, _ cy: Float) {
        let count = Float.random(in: 0..<1) < 0.55 ? 2 : 1
        var spawned = 0
        for p in pawParticles where !p.active {
            p.active = true
            p.x = cx + Float.random(in: -12..<12)
            p.y = cy - Float.random(in: 4..<14)
            p.vx = Float.random(in: -55..<55)
            p.vy = -Float.random(in: 55..<137)
            p.gravity = 330
            p.ageMs = 0
            p.lifeMs = 560 + Float.random(in: 0..<180)
            p.baseScale = 0.56 + Float.random(in: 0..<0.30)
            p.rotationDeg = Float.random(in: -22..<22)
            p.angularVel = Float.random(in: -35..<35)
            p.alpha = 1
            spawned += 1
            if spawned >= count { break }
        }
    }

    private func spawnSweatDrop() {
        for s in sweatDrops where !s.active {
            sweatSideToggle = -sweatSideToggle
            s.active = true
            s.side = sweatSideToggle
            s.offsetX = Float(sweatSideToggle) * (headRadiusX + 4)
            s.offsetY = -6 + Float.random(in: 0..<6)
            s.vx = Float(sweatSideToggle) * Float.random(in: 16..<26)
            s.vy = -14
            s.ageMs = 0
            s.lifeMs = 480 + Float.random(in: 0..<140)
            s.scale = 0.85 + Float.random(in: 0..<0.3)
            break
        }
    }

    private func resetPawRestPositions() {
        leftPaw.tipX = Float(catCenterX) - shoulderOffsetX
        leftPaw.tipY = Float(catCenterY) + shoulderOffsetY + hangPawLength
        rightPaw.tipX = Float(catCenterX) + shoulderOffsetX
        rightPaw.tipY = Float(catCenterY) + shoulderOffsetY + hangPawLength
    }

    private func startLoopIfNeeded() {
        guard displayLink == nil else { return }
        let proxy = DisplayLinkProxy()
        proxy.target = self
        let link = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.tick(_:)))
        link.preferredFramesPerSecond = 60
        link.add(to: .main, forMode: .common)
        displayLink = link
        linkProxy = proxy
        lastFrameTime = 0
    }

    private func stopLoop() {
        displayLink?.invalidate()
        displayLink = nil
        linkProxy?.target = nil
        linkProxy = nil
        lastFrameTime = 0
    }

    private func scheduleNextIdleBlink() {
        blinkTimer?.invalidate()
        let delay = Double.random(in: 2.4..<4.6)
        blinkTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            if !self.isPasswordMode && self.posture == .idleSit && self.expression == .normal {
                self.blinkEndTimeMs = self.nowMs + 135
                self.expression = .blink
                self.startLoopIfNeeded()
            }
            self.scheduleNextIdleBlink()
        }
    }

    func handleTick(_ link: CADisplayLink) {
        let dtMs: Float
        if lastFrameTime == 0 {
            dtMs = 16.6
        } else {
            dtMs = Float(min(40, max(1, (link.timestamp - lastFrameTime) * 1000.0)))
        }
        lastFrameTime = link.timestamp

        let needsMore = stepSimulation(dtMs)
        setNeedsDisplay()
        if !needsMore { stopLoop() }
    }

    private func stepSimulation(_ dtMs: Float) -> Bool {
        let now = nowMs
        let dtSec = dtMs / 1000.0
        var keepRunning = false

        if posture == .activeHang && now - lastKeyDownTimeMs > 580 && !leftPaw.isAnimating && !rightPaw.isAnimating {
            posture = .idleSit
            gazeTargetX = 0
            gazeTargetY = 0
        }
        let targetBlend: Float = posture == .activeHang ? 1 : 0
        if abs(postureBlend - targetBlend) > 0.005 {
            let step = dtMs / 140.0
            postureBlend = postureBlend < targetBlend ? min(1, postureBlend + step) : max(0, postureBlend - step)
            keepRunning = true
        } else {
            postureBlend = targetBlend
        }

        if !isPasswordMode {
            switch expression {
            case .blink:
                if now >= blinkEndTimeMs { expression = .normal } else { keepRunning = true }
            case .angryDelete:
                if now - lastDeleteTimeMs > 230 { expression = .normal } else { keepRunning = true }
            default: break
            }
        }

        let gazeLerp = min(1, max(0, dtMs / 55.0))
        gazeCurrentX += (gazeTargetX - gazeCurrentX) * gazeLerp
        gazeCurrentY += (gazeTargetY - gazeCurrentY) * gazeLerp
        if abs(gazeTargetX - gazeCurrentX) > 0.01 || abs(gazeTargetY - gazeCurrentY) > 0.01 {
            keepRunning = true
        }

        if updatePaw(leftPaw, dtMs) { keepRunning = true }
        if updatePaw(rightPaw, dtMs) { keepRunning = true }

        for p in pawParticles where p.active {
            p.ageMs += dtMs
            if p.ageMs >= p.lifeMs { p.active = false; continue }
            p.vy += p.gravity * dtSec
            p.x += p.vx * dtSec
            p.y += p.vy * dtSec
            p.rotationDeg += p.angularVel * dtSec
            let t = p.ageMs / p.lifeMs
            p.alpha = max(0, min(1, 1 - t * t))
            keepRunning = true
        }

        for s in sweatDrops where s.active {
            s.ageMs += dtMs
            if s.ageMs >= s.lifeMs { s.active = false; continue }
            s.vy += 145 * dtSec
            s.offsetX += s.vx * dtSec
            s.offsetY += s.vy * dtSec
            keepRunning = true
        }

        if comboPopup.active {
            comboPopup.ageMs += dtMs
            if comboPopup.ageMs >= comboPopup.lifeMs { comboPopup.active = false } else { keepRunning = true }
        }
        if posture == .activeHang { keepRunning = true }
        return keepRunning
    }

    private func updatePaw(_ paw: PawState, _ dtMs: Float) -> Bool {
        let anchorX = Float(catCenterX) + (paw.isRight ? shoulderOffsetX : -shoulderOffsetX)
        let anchorY = Float(catCenterY) + shoulderOffsetY
        let restX = anchorX
        let restY = anchorY + hangPawLength

        if paw.phase == .rest {
            paw.tipX = restX
            paw.tipY = restY
            return false
        }

        paw.elapsedMs += dtMs
        switch paw.phase {
        case .extending:
            let t = min(1, max(0, paw.elapsedMs / 38))
            let eased = 1 - (1 - t) * (1 - t)
            paw.tipX = restX + (paw.targetX - restX) * eased
            paw.tipY = restY + (paw.targetY - restY) * eased
            if t >= 1 { paw.phase = .holding; paw.elapsedMs = 0 }
        case .holding:
            paw.tipX = paw.targetX
            paw.tipY = paw.targetY
            if paw.elapsedMs >= 26 { paw.phase = .retracting; paw.elapsedMs = 0 }
        case .retracting:
            let t = min(1, max(0, paw.elapsedMs / 120))
            let eased = t * t * (3 - 2 * t)
            paw.tipX = paw.targetX + (restX - paw.targetX) * eased
            paw.tipY = paw.targetY + (restY - paw.targetY) * eased
            if t >= 1 {
                paw.phase = .rest
                paw.elapsedMs = 0
                paw.tipX = restX
                paw.tipY = restY
            }
        case .rest: break
        }
        return paw.isAnimating
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), bounds.width > 0, bounds.height > 0 else { return }
        drawPawPrintParticles(in: ctx)
        drawComboPopup(in: ctx)
        drawCatCharacter(in: ctx)
        drawSweatDrops(in: ctx)
    }

    private func drawCatCharacter(in ctx: CGContext) {
        if !isPasswordMode && (postureBlend > 0.05 || leftPaw.isAnimating || rightPaw.isAnimating) {
            drawElasticPaw(in: ctx, paw: leftPaw)
            drawElasticPaw(in: ctx, paw: rightPaw)
        }
        let sitScale: CGFloat = isPasswordMode ? 1 : CGFloat(1 - postureBlend)
        drawer.drawCatBodyAndFace(
            in: ctx, skin: skin, cx: catCenterX, cy: catCenterY,
            scale: catScale, sitScale: sitScale, expression: expression,
            gazeX: CGFloat(gazeCurrentX), gazeY: CGFloat(gazeCurrentY),
            isDarkMode: isDarkMode
        )
    }

    private func drawElasticPaw(in ctx: CGContext, paw: PawState) {
        let anchorX: CGFloat = catCenterX + CGFloat(paw.isRight ? shoulderOffsetX : -shoulderOffsetX)
        let anchorY: CGFloat = catCenterY + CGFloat(shoulderOffsetY)
        let tipX: CGFloat = CGFloat(paw.tipX)
        let tipY: CGFloat = paw.phase == .rest
            ? anchorY + CGFloat(hangPawLength * postureBlend)
            : CGFloat(paw.tipY)

        let path = CGMutablePath()
        path.move(to: CGPoint(x: anchorX, y: anchorY))
        if paw.phase == .retracting {
            let t: Float = min(1, max(0, paw.elapsedMs / 120))
            let bendEnvelope = CGFloat(sin(Double(t) * .pi))
            let dx = tipX - anchorX
            let dy = tipY - anchorY
            let len = max(CGFloat(1), (dx * dx + dy * dy).squareRoot())
            let nx = -dy / len
            let ny = dx / len
            let bendPt = min(26, len * 0.22) * bendEnvelope * CGFloat(paw.whipSign)
            let ctrlX = (anchorX + tipX) * 0.5 + nx * bendPt
            let ctrlY = (anchorY + tipY) * 0.5 + ny * bendPt
            path.addQuadCurve(to: CGPoint(x: tipX, y: tipY),
                              control: CGPoint(x: ctrlX, y: ctrlY))
        } else if paw.phase == .rest {
            let curveDir: CGFloat = paw.isRight ? 1 : 0.7
            let ctrlX = anchorX + curveDir * 1.8
            let ctrlY = (anchorY + tipY) * 0.52
            let endX = tipX + (paw.isRight ? 0.6 : 1.2)
            path.addQuadCurve(to: CGPoint(x: endX, y: tipY),
                              control: CGPoint(x: ctrlX, y: ctrlY))
        } else {
            path.addLine(to: CGPoint(x: tipX, y: tipY))
        }

        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        if skin.needsLightOutline || isDarkMode {
            let outline = skin == .black ? UIColor(hex: "#3D424F") : skin.outlineColor
            ctx.setStrokeColor(outline.cgColor)
            ctx.setLineWidth(CGFloat(pawStrokeWidth) + 2.0)
            ctx.addPath(path)
            ctx.strokePath()
        }
        ctx.setStrokeColor((paw.isRight ? skin.rightPawColor : skin.leftPawColor).cgColor)
        ctx.setLineWidth(CGFloat(pawStrokeWidth))
        ctx.addPath(path)
        ctx.strokePath()
    }

    private func drawPawPrintParticles(in ctx: CGContext) {
        for (index, p) in pawParticles.enumerated() where p.active && p.alpha > 0.01 {
            let baseColor: UIColor
            if isDarkMode && skin == .black {
                baseColor = UIColor(hex: "#E8ECF4")
            } else {
                baseColor = index % 2 == 0 ? skin.pawPrintColorPrimary : skin.pawPrintColorSecondary
            }
            ctx.saveGState()
            ctx.translateBy(x: CGFloat(p.x), y: CGFloat(p.y))
            ctx.rotate(by: CGFloat(p.rotationDeg) * .pi / 180.0)
            let s = CGFloat(p.baseScale * (0.85 + 0.15 * p.alpha))
            ctx.scaleBy(x: s, y: s)
            ctx.setFillColor(baseColor.withAlphaComponent(CGFloat(p.alpha) * 225.0 / 255.0).cgColor)
            ctx.addEllipse(in: CGRect(x: -4.6, y: -1.2, width: 9.2, height: 6.6))
            ctx.addEllipse(in: CGRect(x: -7.65, y: -4.05, width: 3.7, height: 3.7))
            ctx.addEllipse(in: CGRect(x: -4.15, y: -7.15, width: 3.9, height: 3.9))
            ctx.addEllipse(in: CGRect(x: 0.25, y: -7.15, width: 3.9, height: 3.9))
            ctx.addEllipse(in: CGRect(x: 3.95, y: -4.05, width: 3.7, height: 3.7))
            ctx.fillPath()
            ctx.restoreGState()
        }
    }

    private func drawSweatDrops(in ctx: CGContext) {
        for s in sweatDrops where s.active {
            let t = min(1, max(0, s.ageMs / s.lifeMs))
            let alpha = CGFloat(sin(Double(t) * .pi)) * 235.0 / 255.0
            let sx = catCenterX + CGFloat(s.offsetX)
            let sy = catCenterY + CGFloat(s.offsetY)
            let angleDeg = atan2(Double(s.vy), Double(s.vx)) * 180.0 / .pi - 90.0

            ctx.saveGState()
            ctx.translateBy(x: sx, y: sy)
            ctx.rotate(by: CGFloat(angleDeg * 0.25) * .pi / 180.0)
            ctx.scaleBy(x: CGFloat(s.scale), y: CGFloat(s.scale))
            ctx.setFillColor(UIColor(hex: "#7BC8FF").withAlphaComponent(alpha).cgColor)
            let drop = CGMutablePath()
            drop.move(to: CGPoint(x: 0, y: -4.2))
            drop.addQuadCurve(to: CGPoint(x: 0, y: 3.0), control: CGPoint(x: 3.0, y: 0.6))
            drop.addQuadCurve(to: CGPoint(x: 0, y: -4.2), control: CGPoint(x: -3.0, y: 0.6))
            drop.closeSubpath()
            ctx.addPath(drop)
            ctx.fillPath()
            ctx.restoreGState()
        }
    }

    private func drawComboPopup(in ctx: CGContext) {
        guard comboPopup.active else { return }
        let t: CGFloat = CGFloat(min(1, max(0, comboPopup.ageMs / comboPopup.lifeMs)))
        let baseX: CGFloat = catCenterX - CGFloat(headRadiusX) - 8
        let baseY: CGFloat = catCenterY - 6 - 12 * t
        let popScale: CGFloat = t < 0.18 ? (0.65 + 0.50 * CGFloat(sin(Double(t / 0.18) * .pi * 0.65))) : 1.0
        let mainAlpha: CGFloat = t > 0.55 ? (1 - (t - 0.55) / 0.45) : 1.0

        let echoAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 17.5),
            .foregroundColor: UIColor(hex: "#FFAE52").withAlphaComponent(t < 0.35 ? (1 - t / 0.35) * 185.0 / 255.0 : 0)
        ]
        if t < 0.35 {
            let echoT = t / 0.35
            let echoSize = (comboPopup.echoText as NSString).size(withAttributes: echoAttrs)
            let es = 1.0 + 0.25 * echoT
            ctx.saveGState()
            ctx.translateBy(x: baseX + 4 + echoSize.width * es, y: baseY - 2 - 6 * echoT)
            ctx.scaleBy(x: es, y: es)
            (comboPopup.echoText as NSString).draw(at: CGPoint(x: -echoSize.width, y: -echoSize.height), withAttributes: echoAttrs)
            ctx.restoreGState()
        }

        let mainAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 14.5),
            .foregroundColor: UIColor(hex: "#FF9B38").withAlphaComponent(mainAlpha)
        ]
        let mainSize = (comboPopup.text as NSString).size(withAttributes: mainAttrs)
        ctx.saveGState()
        ctx.translateBy(x: baseX, y: baseY)
        ctx.scaleBy(x: popScale, y: popScale)
        (comboPopup.text as NSString).draw(at: CGPoint(x: -mainSize.width, y: -mainSize.height * 0.5), withAttributes: mainAttrs)
        ctx.restoreGState()
    }
}
