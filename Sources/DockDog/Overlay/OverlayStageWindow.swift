import AppKit
import CoreGraphics

@MainActor
public final class OverlayStageWindow: NSPanel {
    public static let stageHeight: CGFloat = 430

    private let sim: DogSimulationController
    private let canvasView: StageCanvasView
    private var mouseMonitorTimer: Timer?

    public init(simulation: DogSimulationController) {
        self.sim = simulation
        let geo = simulation.monitor.currentGeometry
        let rect = CGRect(
            x: geo.screenFrame.minX,
            y: geo.screenFrame.minY,
            width: geo.screenFrame.width,
            height: Self.stageHeight
        )
        self.canvasView = StageCanvasView(frame: CGRect(origin: .zero, size: rect.size), simulation: simulation)

        super.init(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = false
        self.hidesOnDeactivate = false
        self.isFloatingPanel = true
        self.becomesKeyOnlyIfNeeded = true
        self.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)
        self.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
        self.ignoresMouseEvents = true
        self.contentView = canvasView

        simulation.onFrameUpdated = { [weak self] in
            self?.handleSimulationFrame()
        }
    }

    public override var canBecomeKey: Bool { false }
    public override var canBecomeMain: Bool { false }

    public func showStage() {
        repositionToScreen()
        orderFrontRegardless()
    }

    public func repositionToScreen() {
        let geo = sim.monitor.currentGeometry
        let targetFrame = CGRect(
            x: geo.screenFrame.minX,
            y: geo.screenFrame.minY,
            width: geo.screenFrame.width,
            height: Self.stageHeight
        )
        if frame != targetFrame {
            setFrame(targetFrame, display: true)
            canvasView.frame = CGRect(origin: .zero, size: targetFrame.size)
        }
    }

    private func handleSimulationFrame() {
        repositionToScreen()
        updateClickThroughHitTesting()
        canvasView.needsDisplay = true
    }

    private func updateClickThroughHitTesting() {
        // Hold Option (⌥) or enable Ghost Mode to always click straight through the dog!
        let optionHeld = NSEvent.modifierFlags.contains(.option)
        if sim.ghostClickThrough || optionHeld {
            if !ignoresMouseEvents && !sim.isBeingDragged {
                ignoresMouseEvents = true
            }
            sim.resetMouseHover()
            return
        }

        if sim.isBeingDragged {
            if ignoresMouseEvents { ignoresMouseEvents = false }
            return
        }

        let mouseScreen = NSEvent.mouseLocation
        let hitRect = sim.dogScreenHitRect.insetBy(dx: -6, dy: -6)
        let insideDog = hitRect.contains(mouseScreen)

        if insideDog {
            if ignoresMouseEvents { ignoresMouseEvents = false }
            sim.handleMouseHoveredOnDog(screenPoint: mouseScreen)
        } else {
            if !ignoresMouseEvents { ignoresMouseEvents = true }
            sim.resetMouseHover()
        }
    }
}

// MARK: - Custom Crisp Pixel-Art Stage View

@MainActor
public final class StageCanvasView: NSView {
    private unowned let sim: DogSimulationController
    private var dragMovedDistance: CGFloat = 0
    private var mouseDownScreenPoint: CGPoint = .zero

    public init(frame frameRect: NSRect, simulation: DogSimulationController) {
        self.sim = simulation
        super.init(frame: frameRect)
        self.wantsLayer = true
        self.layerContentsRedrawPolicy = .onSetNeedsDisplay
        self.layer?.backgroundColor = NSColor.clear.cgColor
        self.layer?.contentsScale = NSScreen.main?.backingScaleFactor ?? 2.0
    }

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateBackingScale()
    }

    public override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateBackingScale()
    }

    private func updateBackingScale() {
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2.0
        layer?.contentsScale = scale
        needsDisplay = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: - Mouse Interaction on Dog

    public override func mouseDown(with event: NSEvent) {
        dragMovedDistance = 0
        mouseDownScreenPoint = NSEvent.mouseLocation
    }

    public override func mouseDragged(with event: NSEvent) {
        let cur = NSEvent.mouseLocation
        dragMovedDistance += hypot(cur.x - mouseDownScreenPoint.x, cur.y - mouseDownScreenPoint.y)
        mouseDownScreenPoint = cur
        if dragMovedDistance > 7 {
            if !sim.isBeingDragged {
                sim.beginDraggingDog(screenPoint: cur)
            } else {
                sim.updateDraggingDog(screenPoint: cur)
            }
        }
    }

    public override func mouseUp(with event: NSEvent) {
        if sim.isBeingDragged {
            sim.endDraggingDog()
        } else if dragMovedDistance <= 7 {
            sim.handleDogClicked()
        }
    }

    public override func rightMouseDown(with event: NSEvent) {
        let menu = buildDogContextMenu()
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    private func buildDogContextMenu() -> NSMenu {
        let menu = NSMenu(title: "DockDog")

        let headerItem = NSMenuItem(title: "🐾 \(sim.selectedBreed.petName) (\(sim.selectedBreed.breedTitle))", action: nil, keyEquivalent: "")
        headerItem.isEnabled = false
        menu.addItem(headerItem)
        menu.addItem(.separator())

        let ballItem = NSMenuItem(title: "🎾 Tennisball werfen", action: #selector(ctxThrowBall), keyEquivalent: "")
        ballItem.target = self
        menu.addItem(ballItem)

        let boneItem = NSMenuItem(title: "🦴 Knochen werfen", action: #selector(ctxThrowBone), keyEquivalent: "")
        boneItem.target = self
        menu.addItem(boneItem)

        let treatItem = NSMenuItem(title: "🥩 Leckerli-Regen!", action: #selector(ctxRainTreats), keyEquivalent: "")
        treatItem.target = self
        menu.addItem(treatItem)

        let flipItem = NSMenuItem(title: "🤸 Rückwärtssalto!", action: #selector(ctxBackflip), keyEquivalent: "")
        flipItem.target = self
        menu.addItem(flipItem)

        let snapItem = NSMenuItem(title: "🪟 Fenster-Schnapper vorführen", action: #selector(ctxWindowSnap), keyEquivalent: "")
        snapItem.target = self
        menu.addItem(snapItem)

        menu.addItem(.separator())

        // Breed submenu
        let breedMenu = NSMenu(title: "Hund wechseln")
        for breed in DogBreed.allCases {
            let item = NSMenuItem(
                title: "\(breed.petName) — \(breed.breedTitle)",
                action: #selector(ctxSelectBreed(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = breed.rawValue
            item.state = (breed == sim.selectedBreed) ? .on : .off
            breedMenu.addItem(item)
        }
        let breedParent = NSMenuItem(title: "🐕 Hund wechseln", action: nil, keyEquivalent: "")
        breedParent.submenu = breedMenu
        menu.addItem(breedParent)

        let openItem = NSMenuItem(title: "🏠 Zwinger & Einstellungen öffnen…", action: #selector(ctxOpenControls), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "DockDog beenden", action: #selector(ctxQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        return menu
    }

    @objc private func ctxThrowBall() { sim.throwToy(.tennisBall) }
    @objc private func ctxThrowBone() { sim.throwToy(.bone) }
    @objc private func ctxRainTreats() { sim.rainTreats() }
    @objc private func ctxBackflip() { sim.triggerBackflip() }
    @objc private func ctxWindowSnap() { sim.previewScenario(.windowSnap) }
    @objc private func ctxOpenControls() { sim.onOpenControlCenterRequested?() }
    @objc private func ctxQuit() { NSApp.terminate(nil) }

    @objc private func ctxSelectBreed(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let breed = DogBreed(rawValue: raw) {
            sim.selectedBreed = breed
        }
    }

    // MARK: - Drawing

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(dirtyRect)

        let geo = sim.monitor.currentGeometry
        let localGroundY = geo.groundY - geo.screenFrame.minY

        // 1. Optional Demo Window Corner (when previewing Window-Snap from control center)
        if let demo = sim.demoWindowTarget {
            drawDemoWindowCorner(ctx: ctx, demo: demo, screenMinX: geo.screenFrame.minX, localGroundY: localGroundY)
        }

        // 2. Optional Hungry Bowl (when battery is low)
        if sim.showHungryBowl {
            drawHungryBowl(ctx: ctx, x: sim.posX - geo.screenFrame.minX + (sim.facingLeft ? -44 : 44), y: localGroundY)
        }

        // 3. Bouncing Toys
        drawToys(ctx: ctx, screenMinX: geo.screenFrame.minX, localGroundY: localGroundY)

        // 4. Pixel-Art Dog!
        drawDog(ctx: ctx, screenMinX: geo.screenFrame.minX, localGroundY: localGroundY)

        // 5. Particles
        drawParticles(ctx: ctx, screenMinX: geo.screenFrame.minX, localGroundY: localGroundY)

        // 6. Speech Bubble
        if let bubble = sim.speechBubble {
            drawSpeechBubble(ctx: ctx, bubble: bubble, screenMinX: geo.screenFrame.minX, localGroundY: localGroundY)
        }
    }

    private func drawDemoWindowCorner(
        ctx: CGContext,
        demo: DemoWindowTarget,
        screenMinX: CGFloat,
        localGroundY: CGFloat
    ) {
        let alpha = min(1.0, demo.remaining * 1.5)
        let w: CGFloat = 220
        let h: CGFloat = 115
        let x = (demo.centerX - screenMinX) - w * 0.5
        let y = localGroundY + demo.bottomYAboveGround

        ctx.saveGState()
        let winRect = CGRect(x: x, y: y, width: w, height: h)
        let path = CGPath(roundedRect: winRect, cornerWidth: 10, cornerHeight: 10, transform: nil)
        ctx.setFillColor(NSColor(calibratedWhite: 0.98, alpha: 0.90 * alpha).cgColor)
        ctx.addPath(path)
        ctx.fillPath()

        ctx.setStrokeColor(NSColor.systemBlue.withAlphaComponent(0.75 * alpha).cgColor)
        ctx.setLineWidth(2.0)
        ctx.addPath(path)
        ctx.strokePath()

        // macOS traffic-light dots at top of mock window
        let dotColors: [NSColor] = [.systemRed, .systemYellow, .systemGreen]
        for (i, c) in dotColors.enumerated() {
            ctx.setFillColor(c.withAlphaComponent(alpha).cgColor)
            ctx.fillEllipse(in: CGRect(x: x + 12 + CGFloat(i) * 16, y: y + h - 20, width: 10, height: 10))
        }

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: NSColor.darkGray.withAlphaComponent(alpha)
        ]
        let str = NSAttributedString(string: "🪟 \(demo.title)", attributes: attrs)
        str.draw(at: CGPoint(x: x + 66, y: y + h - 23))
        ctx.restoreGState()
    }

    private func drawHungryBowl(ctx: CGContext, x: CGFloat, y: CGFloat) {
        ctx.saveGState()
        let bowlRect = CGRect(x: x - 16, y: y, width: 32, height: 11)
        let path = CGPath(roundedRect: bowlRect, cornerWidth: 4, cornerHeight: 4, transform: nil)
        ctx.setFillColor(NSColor.systemRed.cgColor)
        ctx.addPath(path)
        ctx.fillPath()
        ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.75).cgColor)
        ctx.setLineWidth(2.0)
        ctx.addPath(path)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func snapToBackingPixel(_ value: CGFloat) -> CGFloat {
        let bs = window?.backingScaleFactor ?? 2.0
        return (value * bs).rounded() / bs
    }

    private func drawToys(ctx: CGContext, screenMinX: CGFloat, localGroundY: CGFloat) {
        let useHD = (sim.spriteStyle == .hdVector)
        for toy in sim.toys {
            let cgOpt = useHD
                ? DogHDVectorRenderer.shared.toyImage(for: toy.kind)
                : DogPixelRenderer.shared.toyImage(for: toy.kind)
            guard let cgImg = cgOpt else { continue }

            let size: CGFloat = snapToBackingPixel(16 * max(2.2, sim.pixelScale * 0.85))
            let localX = snapToBackingPixel(toy.x - screenMinX)
            let localY = snapToBackingPixel(localGroundY + toy.yAboveGround)

            // Shadow on Dock
            let shadowScale = max(0.3, 1.0 - toy.yAboveGround / 280.0)
            ctx.setFillColor(NSColor(calibratedWhite: 0, alpha: 0.22 * shadowScale).cgColor)
            ctx.fillEllipse(in: CGRect(x: localX - 10 * shadowScale, y: localGroundY - 2, width: 20 * shadowScale, height: 5))

            ctx.saveGState()
            ctx.interpolationQuality = useHD ? .high : .none
            ctx.translateBy(x: localX, y: localY + size * 0.45)
            ctx.rotate(by: -toy.rotation)
            ctx.draw(cgImg, in: CGRect(x: -size * 0.5, y: -size * 0.5, width: size, height: size))
            ctx.restoreGState()
        }
    }

    private func drawDog(ctx: CGContext, screenMinX: CGFloat, localGroundY: CGFloat) {
        let spriteKey = DogSpriteKey(
            breed: sim.selectedBreed,
            pose: sim.currentPose,
            expression: sim.currentExpression,
            heldItem: sim.heldItem,
            accessory: sim.accessory,
            facingLeft: sim.facingLeft
        )

        let useHD = (sim.spriteStyle == .hdVector)
        let cgOpt = useHD
            ? DogHDVectorRenderer.shared.image(for: spriteKey)
            : DogPixelRenderer.shared.image(for: spriteKey)
        guard let cgImg = cgOpt else { return }

        let bs = window?.backingScaleFactor ?? 2.0
        // For retro pixel mode, snap scale to exact integer physical Retina pixels per sprite texel!
        let scale: CGFloat = useHD
            ? sim.pixelScale
            : max(1.0, (sim.pixelScale * bs).rounded() / bs)

        let spriteW = CGFloat(DogPixelRenderer.canvasWidth) * scale
        let spriteH = CGFloat(DogPixelRenderer.canvasHeight) * scale

        let bottomPaddingRows = CGFloat(DogPixelRenderer.canvasHeight - 1 - DogPixelRenderer.groundRow)
        let isDeforming = abs(sim.squashX - 1.0) > 0.015 || abs(sim.squashY - 1.0) > 0.015 || sim.rotationRadians != 0

        let localX = isDeforming ? (sim.posX - screenMinX) : snapToBackingPixel(sim.posX - screenMinX)
        let pawAnchorY = isDeforming ? (localGroundY + sim.yAboveGround) : snapToBackingPixel(localGroundY + sim.yAboveGround)

        ctx.saveGState()
        ctx.interpolationQuality = useHD ? .high : .none

        if isDeforming {
            ctx.translateBy(x: localX, y: pawAnchorY + (spriteH * 0.35))
            if sim.rotationRadians != 0 {
                ctx.rotate(by: sim.rotationRadians)
            }
            ctx.scaleBy(x: sim.squashX, y: sim.squashY)

            let drawRect = CGRect(
                x: -spriteW * 0.5,
                y: -(spriteH * 0.35) - bottomPaddingRows * scale,
                width: spriteW,
                height: spriteH
            )
            ctx.draw(cgImg, in: drawRect)
        } else {
            // Exact pixel-snapped drawing on Retina backing grid -> maximum sharpness!
            let drawRect = CGRect(
                x: snapToBackingPixel(localX - spriteW * 0.5),
                y: snapToBackingPixel(pawAnchorY - bottomPaddingRows * scale),
                width: snapToBackingPixel(spriteW),
                height: snapToBackingPixel(spriteH)
            )
            ctx.draw(cgImg, in: drawRect)
        }
        ctx.restoreGState()
    }

    private func drawParticles(ctx: CGContext, screenMinX: CGFloat, localGroundY: CGFloat) {
        for p in sim.particles {
            let alpha = max(0, 1.0 - CGFloat(p.life / p.maxLife))
            let px = p.x - screenMinX
            let py = localGroundY + p.yAboveGround

            switch p.glyph {
            case .dirt:
                ctx.setFillColor(p.color.withAlphaComponent(alpha).cgColor)
                ctx.fill(CGRect(x: px - 3, y: py - 3, width: 6 * p.scale, height: 6 * p.scale))
            case .smoke:
                ctx.setFillColor(NSColor.white.withAlphaComponent(0.75 * alpha).cgColor)
                let r = 8 * p.scale
                ctx.fillEllipse(in: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2))
            case .chompText:
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 16, weight: .black),
                    .foregroundColor: NSColor(calibratedRed: 1.0, green: 0.26, blue: 0.18, alpha: alpha),
                    .strokeColor: NSColor.white.withAlphaComponent(alpha),
                    .strokeWidth: -4.0
                ]
                let s = NSAttributedString(string: "💥 SCHNAPP!", attributes: attrs)
                s.draw(at: CGPoint(x: px - 48, y: py))
            default:
                let symbol: String
                switch p.glyph {
                case .heart: symbol = "♥"
                case .musicNoteA: symbol = "♪"
                case .musicNoteB: symbol = "♫"
                case .zzz: symbol = "Zzz"
                case .spark: symbol = "⚡"
                case .star: symbol = "✦"
                default: symbol = "•"
                }
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 15 * p.scale, weight: .bold),
                    .foregroundColor: p.color.withAlphaComponent(alpha)
                ]
                let str = NSAttributedString(string: symbol, attributes: attrs)
                str.draw(at: CGPoint(x: px - 6, y: py))
            }
        }
    }

    private func drawSpeechBubble(
        ctx: CGContext,
        bubble: SpeechBubbleState,
        screenMinX: CGFloat,
        localGroundY: CGFloat
    ) {
        let fadeIn = min(1.0, (bubble.totalDuration - bubble.remaining) / 0.12)
        let fadeOut = min(1.0, bubble.remaining / 0.25)
        let alpha = CGFloat(min(fadeIn, fadeOut))
        guard alpha > 0.02 else { return }

        let font = NSFont.systemFont(ofSize: 12.5, weight: .semibold)
        let textAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(calibratedRed: 0.12, green: 0.13, blue: 0.16, alpha: alpha)
        ]
        let attrStr = NSAttributedString(string: bubble.text, attributes: textAttrs)
        let maxBubbleWidth: CGFloat = 260
        let textBounds = attrStr.boundingRect(
            with: NSSize(width: maxBubbleWidth, height: 80),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )

        let padX: CGFloat = 12
        let padY: CGFloat = 7
        let boxW = ceil(textBounds.width) + padX * 2
        let boxH = ceil(textBounds.height) + padY * 2

        let dogLocalX = sim.posX - screenMinX
        let headTopY = localGroundY + sim.yAboveGround + CGFloat(24) * sim.pixelScale

        let boxX = max(14, min(bounds.width - boxW - 14, dogLocalX - boxW * 0.5))
        let boxY = min(bounds.height - boxH - 10, headTopY + 12)
        let boxRect = CGRect(x: boxX, y: boxY, width: boxW, height: boxH)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 6, color: NSColor.black.withAlphaComponent(0.20 * alpha).cgColor)

        let path = CGMutablePath()
        path.addRoundedRect(in: boxRect, cornerWidth: 10, cornerHeight: 10)

        // Pointer triangle toward dog
        let tipX = max(boxX + 16, min(boxX + boxW - 16, dogLocalX))
        path.move(to: CGPoint(x: tipX - 6, y: boxY))
        path.addLine(to: CGPoint(x: tipX, y: boxY - 7))
        path.addLine(to: CGPoint(x: tipX + 6, y: boxY))
        path.closeSubpath()

        ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.96 * alpha).cgColor)
        ctx.addPath(path)
        ctx.fillPath()

        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setStrokeColor(NSColor(calibratedWhite: 0.12, alpha: 0.85 * alpha).cgColor)
        ctx.setLineWidth(1.8)
        ctx.addPath(path)
        ctx.strokePath()

        attrStr.draw(
            with: CGRect(x: boxX + padX, y: boxY + padY - 1, width: ceil(textBounds.width) + 2, height: ceil(textBounds.height) + 2),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
        ctx.restoreGState()
    }
}
