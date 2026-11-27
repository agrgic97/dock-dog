import AppKit
import CoreGraphics

public enum DogExpression: Hashable, Sendable {
    case happy
    case panting
    case fierceSnap
    case angryBark
    case sleepy
    case dizzy
    case surprised
    case howling
}

public enum HeldItem: Hashable, Sendable {
    case none
    case clipboardScroll
    case tennisBall
    case bone
    case treat
    case slipper
}

public enum HeadAccessory: Hashable, Sendable {
    case none
    case nerdGlasses
    case sunglasses
}

public enum DogPose: Hashable, Sendable {
    case walk(frame: Int)
    case run(frame: Int)
    case sit(wagFrame: Int)
    case crouch(wagFrame: Int)
    case leap(mouthOpen: Bool)
    case sniffDig(frame: Int)
    case groove(frame: Int)
    case sleep(breathFrame: Int)
    case bellyRub(kickFrame: Int)
    case dizzy(frame: Int)
    case dangling(swingFrame: Int)
    case skid
}

public struct DogSpriteKey: Hashable, Sendable {
    public let breed: DogBreed
    public let pose: DogPose
    public let expression: DogExpression
    public let heldItem: HeldItem
    public let accessory: HeadAccessory
    public let facingLeft: Bool

    public init(
        breed: DogBreed,
        pose: DogPose,
        expression: DogExpression = .happy,
        heldItem: HeldItem = .none,
        accessory: HeadAccessory = .none,
        facingLeft: Bool = false
    ) {
        self.breed = breed
        self.pose = pose
        self.expression = expression
        self.heldItem = heldItem
        self.accessory = accessory
        self.facingLeft = facingLeft
    }
}

public enum ToyKind: String, CaseIterable, Sendable {
    case tennisBall
    case bone
    case treat
}

@MainActor
public final class DogPixelRenderer {
    public static let shared = DogPixelRenderer()

    public static let canvasWidth = 46
    public static let canvasHeight = 40
    public static let groundRow = 34 // y index (0 = top) where paws stand

    private var spriteCache: [DogSpriteKey: CGImage] = [:]
    private var toyCache: [ToyKind: CGImage] = [:]

    private let outlineColor = PixelColor.hex(0x231712)
    private let noseColor = PixelColor.hex(0x1C1412)
    private let eyeDark = PixelColor.hex(0x181210)
    private let eyeShine = PixelColor.hex(0xFFFFFF)
    private let tonguePink = PixelColor.hex(0xFB7185)
    private let mouthInside = PixelColor.hex(0x7F1D3A)
    private let fangWhite = PixelColor.hex(0xFFFFFF)
    private let innerEarPink = PixelColor.hex(0xF29B91)
    private let tagGold = PixelColor.hex(0xFBBF24)

    private init() {}

    public func image(for key: DogSpriteKey) -> CGImage? {
        if let cached = spriteCache[key] {
            return cached
        }
        let w = Self.canvasWidth
        let h = Self.canvasHeight
        var base = PixelGrid(width: w, height: h)
        var detail = PixelGrid(width: w, height: h)

        composeDog(key: key, into: &base, detail: &detail)

        // Build outlined composite
        var finalGrid = PixelGrid(width: w, height: h)

        // Subtle shadow directly on ground row unless high in the air
        drawContactShadow(for: key.pose, breed: key.breed, into: &finalGrid)

        // Automatic 1px warm espresso silhouette outline around base pixels
        for y in 0..<h {
            for x in 0..<w {
                if let c = base.get(x, y) {
                    finalGrid.set(x, y, c)
                } else if base.hasAdjacent4(x, y) {
                    finalGrid.set(x, y, outlineColor)
                }
            }
        }

        // Overlay crisp interior details & accessories
        for y in 0..<h {
            for x in 0..<w {
                if let d = detail.get(x, y) {
                    finalGrid.set(x, y, d)
                }
            }
        }

        if key.facingLeft {
            finalGrid = finalGrid.mirroredHorizontally()
        }

        guard let cg = finalGrid.makeCGImage() else { return nil }
        if spriteCache.count > 600 {
            spriteCache.removeAll(keepingCapacity: true)
        }
        spriteCache[key] = cg
        return cg
    }

    public func nsImage(for key: DogSpriteKey, pixelScale: CGFloat = 3.0) -> NSImage? {
        guard let cg = image(for: key) else { return nil }
        let size = NSSize(
            width: CGFloat(Self.canvasWidth) * pixelScale,
            height: CGFloat(Self.canvasHeight) * pixelScale
        )
        let img = NSImage(size: size)
        img.lockFocus()
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.interpolationQuality = .none
            ctx.draw(cg, in: CGRect(origin: .zero, size: size))
        }
        img.unlockFocus()
        return img
    }

    public func toyImage(for kind: ToyKind) -> CGImage? {
        if let cached = toyCache[kind] { return cached }
        var base = PixelGrid(width: 16, height: 16)
        var detail = PixelGrid(width: 16, height: 16)

        switch kind {
        case .tennisBall:
            base.fillCircle(cx: 8, cy: 8, radius: 4, color: .hex(0xBEF264))
            base.fillRect(x: 6, y: 5, w: 3, h: 2, color: .hex(0xD9F99D))
            // White tennis ball seam curve
            detail.set(5, 6, .hex(0xFFFFFF))
            detail.set(6, 7, .hex(0xFFFFFF))
            detail.set(6, 8, .hex(0xFFFFFF))
            detail.set(5, 9, .hex(0xFFFFFF))
            detail.set(10, 6, .hex(0xFFFFFF))
            detail.set(9, 7, .hex(0xFFFFFF))
            detail.set(9, 8, .hex(0xFFFFFF))
            detail.set(10, 9, .hex(0xFFFFFF))
        case .bone:
            let boneWhite = PixelColor.hex(0xF8FAFC)
            let boneShade = PixelColor.hex(0xCBD5E1)
            base.fillRect(x: 4, y: 7, w: 8, h: 3, color: boneWhite)
            base.fillRect(x: 2, y: 5, w: 3, h: 3, color: boneWhite)
            base.fillRect(x: 2, y: 8, w: 3, h: 3, color: boneShade)
            base.fillRect(x: 11, y: 5, w: 3, h: 3, color: boneWhite)
            base.fillRect(x: 11, y: 8, w: 3, h: 3, color: boneShade)
            base.fillRect(x: 4, y: 9, w: 8, h: 1, color: boneShade)
        case .treat:
            // Cute meaty dog biscuit / steak
            base.fillRoundedRect(x: 3, y: 5, w: 10, h: 7, color: .hex(0xB93829))
            base.fillRect(x: 4, y: 6, w: 7, h: 4, color: .hex(0xE05344))
            detail.fillRect(x: 8, y: 7, w: 2, h: 2, color: .hex(0xFFF1F2))
        }

        var final = PixelGrid(width: 16, height: 16)
        for y in 0..<16 {
            for x in 0..<16 {
                if let c = base.get(x, y) {
                    final.set(x, y, c)
                } else if base.hasAdjacent4(x, y) {
                    final.set(x, y, outlineColor)
                }
                if let d = detail.get(x, y) {
                    final.set(x, y, d)
                }
            }
        }
        guard let cg = final.makeCGImage() else { return nil }
        toyCache[kind] = cg
        return cg
    }

    // MARK: - Breed + Pose Composition

    private func composeDog(key: DogSpriteKey, into base: inout PixelGrid, detail: inout PixelGrid) {
        let breed = key.breed
        switch key.pose {
        case .sleep(let breathFrame):
            drawSleepingDog(breed: breed, breathFrame: breathFrame, heldItem: key.heldItem, into: &base, detail: &detail)
        case .bellyRub(let kickFrame):
            drawBellyRubDog(breed: breed, kickFrame: kickFrame, into: &base, detail: &detail)
        case .dangling(let swingFrame):
            drawDanglingDog(breed: breed, swingFrame: swingFrame, into: &base, detail: &detail)
        case .sit(let wagFrame):
            drawSittingDog(
                breed: breed,
                wagFrame: wagFrame,
                headOffsetY: 0,
                expression: key.expression,
                heldItem: key.heldItem,
                accessory: key.accessory,
                into: &base,
                detail: &detail
            )
        case .groove(let frame):
            let bob = (frame % 2 == 0) ? -1 : 1
            drawSittingDog(
                breed: breed,
                wagFrame: frame,
                headOffsetY: bob,
                expression: .happy,
                heldItem: key.heldItem,
                accessory: key.accessory,
                into: &base,
                detail: &detail
            )
        default:
            drawStandingOrActionDog(key: key, into: &base, detail: &detail)
        }
    }

    private func drawContactShadow(for pose: DogPose, breed: DogBreed, into grid: inout PixelGrid) {
        switch pose {
        case .leap, .dangling:
            return
        default:
            let halfSpan = max(5, breed.torsoLength / 2 + 1)
            let cx = 21
            for dx in -halfSpan...halfSpan {
                let edgeDist = halfSpan - abs(dx)
                let alpha: UInt8 = edgeDist == 0 ? 26 : (edgeDist == 1 ? 42 : 58)
                grid.set(cx + dx, Self.groundRow + 1, PixelColor(15, 18, 25, alpha))
            }
        }
    }

    private func drawSleepingDog(
        breed: DogBreed,
        breathFrame: Int,
        heldItem: HeldItem,
        into base: inout PixelGrid,
        detail: inout PixelGrid
    ) {
        let gy = Self.groundRow
        let breath = (breathFrame % 2 == 0) ? 0 : 1
        let bodyW = max(13, breed.torsoLength + 1)
        let bodyH = 7 + breath
        let leftX = 22 - bodyW / 2

        // Curled donut torso
        base.fillRoundedRect(x: leftX, y: gy - bodyH + 1, w: bodyW, h: bodyH, color: breed.coatPrimary)
        base.fillRect(x: leftX + 2, y: gy - 2, w: bodyW - 4, h: 2, color: breed.coatSecondary)

        if let spot = breed.spotColor {
            base.fillRect(x: leftX + 4, y: gy - 5, w: 2, h: 2, color: spot)
            base.fillRect(x: leftX + 9, y: gy - 4, w: 2, h: 1, color: spot)
        }

        // Curled tail resting on left side
        base.fillRoundedRect(x: leftX - 2, y: gy - 5, w: 4, h: 4, color: breed.coatPrimary.lightened(1.08))

        // Tucked head on right front
        let hx = leftX + bodyW - 6
        let hy = gy - 7
        base.fillRoundedRect(x: hx, y: hy, w: 8, h: 7, color: breed.coatPrimary)
        base.fillRect(x: hx + 5, y: hy + 3, w: 4, h: 3, color: breed.snoutColor)
        detail.set(hx + 8, hy + 3, noseColor)

        // Ears relaxed
        drawEars(breed: breed, headX: hx, headY: hy, bounce: 1, into: &base, detail: &detail)

        // Closed peaceful eyes "- -"
        detail.set(hx + 4, hy + 3, eyeDark)
        detail.set(hx + 5, hy + 3, eyeDark)

        if heldItem == .slipper {
            drawHeldItem(.slipper, mouthX: hx + 8, mouthY: hy + 5, into: &base, detail: &detail)
        }
    }

    private func drawBellyRubDog(
        breed: DogBreed,
        kickFrame: Int,
        into base: inout PixelGrid,
        detail: inout PixelGrid
    ) {
        let gy = Self.groundRow
        let w = breed.torsoLength + 1
        let leftX = 21 - w / 2

        // Back resting on floor, soft belly facing up!
        base.fillRoundedRect(x: leftX, y: gy - 6, w: w, h: 7, color: breed.coatPrimary)
        base.fillRoundedRect(x: leftX + 2, y: gy - 6, w: w - 4, h: 4, color: breed.coatSecondary)

        // 4 little stubby legs waving in the air!
        let kickA = (kickFrame % 2 == 0) ? -2 : 0
        let kickB = (kickFrame % 2 == 0) ? 0 : -2
        base.fillRect(x: leftX + 2, y: gy - 9 + kickA, w: 2, h: 4, color: breed.coatPrimary.darkened(0.85))
        base.fillRect(x: leftX + 5, y: gy - 9 + kickB, w: 2, h: 4, color: breed.coatSecondary)
        base.fillRect(x: leftX + w - 6, y: gy - 9, w: 2, h: 4, color: breed.coatPrimary.darkened(0.85))
        base.fillRect(x: leftX + w - 3, y: gy - 8, w: 2, h: 3, color: breed.coatSecondary)

        // Happy head on right
        let hx = leftX + w - 2
        let hy = gy - 7
        base.fillRoundedRect(x: hx, y: hy, w: 8, h: 7, color: breed.coatPrimary)
        base.fillRect(x: hx + 5, y: hy + 2, w: 4, h: 3, color: breed.snoutColor)
        detail.set(hx + 8, hy + 2, noseColor)

        // Happy "^" eye & lolling pink tongue!
        detail.set(hx + 4, hy + 3, eyeDark)
        detail.set(hx + 5, hy + 2, eyeDark)
        detail.set(hx + 6, hy + 3, eyeDark)
        detail.fillRect(x: hx + 6, y: hy + 5, w: 2, h: 2, color: tonguePink)

        // Wagging tail on left
        let tailLift = (kickFrame % 2 == 0) ? -1 : 1
        base.fillRect(x: leftX - 3, y: gy - 4 + tailLift, w: 3, h: 2, color: breed.coatPrimary)
    }

    private func drawDanglingDog(
        breed: DogBreed,
        swingFrame: Int,
        into base: inout PixelGrid,
        detail: inout PixelGrid
    ) {
        let sway = (swingFrame % 2 == 0) ? -1 : 1
        let cx = 22 + sway

        // Head near top (held gently by cursor at scruff!)
        let hx = cx - 3
        let hy = 8
        base.fillRoundedRect(x: hx, y: hy, w: 9, h: 8, color: breed.coatPrimary)
        base.fillRect(x: hx + 6, y: hy + 3, w: 4, h: 4, color: breed.snoutColor)
        drawEars(breed: breed, headX: hx, headY: hy, bounce: 1, into: &base, detail: &detail)
        drawEyes(expression: .surprised, eyeX: hx + 5, eyeY: hy + 2, breed: breed, into: &detail)
        detail.set(hx + 9, hy + 3, noseColor)

        // Collar
        base.fillRect(x: cx - 3, y: hy + 8, w: 7, h: 2, color: breed.collarColor)
        detail.set(cx + 2, hy + 9, tagGold)

        // Hanging elongated torso
        let bodyH = min(13, breed.torsoLength)
        base.fillRoundedRect(x: cx - 4, y: hy + 9, w: 8, h: bodyH, color: breed.coatPrimary)
        base.fillRect(x: cx + 1, y: hy + 10, w: 3, h: bodyH - 2, color: breed.coatSecondary)
        if let spot = breed.spotColor {
            base.fillRect(x: cx - 2, y: hy + 12, w: 2, h: 2, color: spot)
            base.fillRect(x: cx - 1, y: hy + 17, w: 2, h: 2, color: spot)
        }

        // Front dangling arms
        base.fillRect(x: cx + 3, y: hy + 11, w: 3, h: 4, color: breed.coatSecondary)
        // Hind dangling legs at bottom
        let bottomY = hy + 9 + bodyH
        base.fillRect(x: cx - 3 + sway, y: bottomY, w: 2, h: 5, color: breed.coatPrimary.darkened(0.85))
        base.fillRect(x: cx + 1 - sway, y: bottomY, w: 2, h: 5, color: breed.coatSecondary)
        // Drooping tail
        base.fillRect(x: cx - 6, y: bottomY - 3, w: 3, h: 3, color: breed.coatPrimary)
    }

    private func drawSittingDog(
        breed: DogBreed,
        wagFrame: Int,
        headOffsetY: Int,
        expression: DogExpression,
        heldItem: HeldItem,
        accessory: HeadAccessory,
        into base: inout PixelGrid,
        detail: inout PixelGrid
    ) {
        let gy = Self.groundRow
        let rumpX = 16

        // Rump / lower torso planted on Dock
        base.fillRoundedRect(x: rumpX, y: gy - 8, w: 10, h: 9, color: breed.coatPrimary)
        // Upper chest angled upward
        base.fillRoundedRect(x: rumpX + 3, y: gy - 13, w: 9, h: 8, color: breed.coatPrimary)
        // Fluffy chest bib
        base.fillRect(x: rumpX + 9, y: gy - 11, w: 3, h: 7, color: breed.coatSecondary)

        if let spot = breed.spotColor {
            base.fillRect(x: rumpX + 2, y: gy - 6, w: 2, h: 2, color: spot)
            base.fillRect(x: rumpX + 5, y: gy - 10, w: 2, h: 2, color: spot)
        }

        // Planted front legs & hind paw
        base.fillRect(x: rumpX + 8, y: gy - 4, w: 3, h: 5, color: breed.coatPrimary)
        base.fillRect(x: rumpX + 8, y: gy - 1, w: 4, h: 2, color: breed.coatSecondary)
        base.fillRect(x: rumpX + 2, y: gy - 2, w: 5, h: 3, color: breed.coatSecondary)

        // Wagging tail behind rump
        drawTail(breed: breed, anchorX: rumpX, anchorY: gy - 5, wagFrame: wagFrame, into: &base)

        // Collar
        base.fillRect(x: rumpX + 5, y: gy - 14, w: 7, h: 2, color: breed.collarColor)
        detail.set(rumpX + 11, gy - 13, tagGold)

        // Head
        let howlLift = (expression == .howling) ? -2 : 0
        let hx = rumpX + 4
        let hy = gy - 22 + headOffsetY + howlLift
        drawHead(
            breed: breed,
            hx: hx,
            hy: hy,
            earBounce: headOffsetY,
            expression: expression,
            mouthOpen: expression == .howling || expression == .angryBark || expression == .fierceSnap,
            heldItem: heldItem,
            accessory: accessory,
            into: &base,
            detail: &detail
        )
    }

    private func drawStandingOrActionDog(
        key: DogSpriteKey,
        into base: inout PixelGrid,
        detail: inout PixelGrid
    ) {
        let breed = key.breed
        let gy = Self.groundRow
        let torsoW = breed.torsoLength
        let torsoH = breed.torsoHeight
        let legH = breed.legLength

        var bodyLeft = 20 - torsoW / 2
        var frontShoulderDrop = 0
        var rearHipDrop = 0
        var bodyBob = 0
        var earBounce = 0
        var wagFrame = 0
        var legFrame = 0
        var isGallop = false
        var isAirborne = false
        var mouthOpen = false
        var sniffHeadDrop = 0

        switch key.pose {
        case .walk(let frame):
            legFrame = frame % 4
            wagFrame = frame
            bodyBob = (legFrame % 2 == 0) ? 0 : -1
        case .run(let frame):
            legFrame = frame % 4
            wagFrame = frame
            isGallop = true
            bodyBob = (legFrame == 1 || legFrame == 2) ? -2 : 0
            earBounce = (legFrame % 2 == 0) ? -1 : 1
        case .crouch(let wf):
            frontShoulderDrop = 3
            rearHipDrop = -1
            wagFrame = wf
            earBounce = 1
        case .leap(let open):
            isAirborne = true
            bodyBob = -5
            frontShoulderDrop = -2
            rearHipDrop = 2
            earBounce = -1
            mouthOpen = open
        case .sniffDig(let frame):
            sniffHeadDrop = 5 + (frame % 2)
            frontShoulderDrop = 2
            wagFrame = frame
            legFrame = frame % 4
        case .dizzy(let frame):
            bodyBob = (frame % 2 == 0) ? 0 : 1
            wagFrame = frame
            bodyLeft += (frame % 2 == 0) ? -1 : 1
        case .skid:
            rearHipDrop = 2
            frontShoulderDrop = -1
        default:
            break
        }

        if key.expression == .angryBark || key.expression == .fierceSnap {
            mouthOpen = mouthOpen || (key.expression == .angryBark)
        }

        let rearTopY = gy - legH - torsoH + bodyBob + rearHipDrop
        let frontTopY = gy - legH - torsoH + bodyBob + frontShoulderDrop

        // Back-layer legs (slightly shaded for depth!)
        drawLegs(
            breed: breed,
            bodyLeft: bodyLeft,
            torsoW: torsoW,
            rearBottomY: rearTopY + torsoH,
            frontBottomY: frontTopY + torsoH,
            legH: legH,
            frame: (legFrame + 2) % 4,
            isGallop: isGallop,
            isAirborne: isAirborne,
            isSkid: key.pose == .skid,
            isDigging: { if case .sniffDig = key.pose { return true }; return false }(),
            shadedBackLayer: true,
            into: &base
        )

        // Torso (interpolated slope from rear to front so crouch & leap look super dynamic!)
        for dx in 0..<torsoW {
            let t = Double(dx) / Double(max(1, torsoW - 1))
            let colTop = Int(round(Double(rearTopY) * (1.0 - t) + Double(frontTopY) * t))
            let trimEnds = (dx == 0 || dx == torsoW - 1) ? 1 : 0
            for dy in trimEnds..<(torsoH - trimEnds) {
                let py = colTop + dy
                let isBelly = dy >= torsoH - 2 && dx > 1 && dx < torsoW - 1
                let isTopHighlight = dy == trimEnds && dx > 1 && dx < torsoW - 2
                let color: PixelColor
                if isBelly {
                    color = breed.coatSecondary
                } else if isTopHighlight {
                    color = breed.coatPrimary.lightened(1.08)
                } else {
                    color = breed.coatPrimary
                }
                base.set(bodyLeft + dx, py, color)
            }
        }

        // Breed chest bibs, shawls & saddles
        if breed.hasCollieShawl || breed == .corgi || breed == .shiba || breed == .husky || breed == .frenchBulldog || breed == .bernese {
            base.fillRect(x: bodyLeft + torsoW - 3, y: frontTopY + 1, w: 4, h: torsoH - 2, color: breed.coatSecondary)
        }
        if let saddle = breed.saddleColor {
            base.fillRect(x: bodyLeft + 2, y: rearTopY + 1, w: torsoW - 5, h: 3, color: saddle)
        }

        // Dalmatian spots on torso
        if let spot = breed.spotColor {
            base.fillRect(x: bodyLeft + 3, y: rearTopY + 2, w: 2, h: 2, color: spot)
            base.fillRect(x: bodyLeft + 7, y: rearTopY + 3, w: 3, h: 2, color: spot)
            base.fillRect(x: bodyLeft + 11, y: frontTopY + 1, w: 2, h: 2, color: spot)
        }

        // Front-layer legs
        drawLegs(
            breed: breed,
            bodyLeft: bodyLeft,
            torsoW: torsoW,
            rearBottomY: rearTopY + torsoH,
            frontBottomY: frontTopY + torsoH,
            legH: legH,
            frame: legFrame,
            isGallop: isGallop,
            isAirborne: isAirborne,
            isSkid: key.pose == .skid,
            isDigging: { if case .sniffDig = key.pose { return true }; return false }(),
            shadedBackLayer: false,
            into: &base
        )

        // Tail
        drawTail(breed: breed, anchorX: bodyLeft, anchorY: rearTopY + 1, wagFrame: wagFrame, into: &base)

        // Collar
        let collarX = bodyLeft + torsoW - 4
        let collarY = frontTopY - 1 + (sniffHeadDrop / 2)
        base.fillRect(x: collarX, y: collarY, w: 6, h: 2, color: breed.collarColor)
        detail.set(collarX + 5, collarY + 1, tagGold)

        // Head
        let hx = bodyLeft + torsoW - 5 + (sniffHeadDrop > 0 ? 2 : 0)
        let hy = frontTopY - 8 + sniffHeadDrop
        drawHead(
            breed: breed,
            hx: hx,
            hy: hy,
            earBounce: earBounce,
            expression: key.expression,
            mouthOpen: mouthOpen,
            heldItem: key.heldItem,
            accessory: key.accessory,
            into: &base,
            detail: &detail
        )
    }

    private func drawLegs(
        breed: DogBreed,
        bodyLeft: Int,
        torsoW: Int,
        rearBottomY: Int,
        frontBottomY: Int,
        legH: Int,
        frame: Int,
        isGallop: Bool,
        isAirborne: Bool,
        isSkid: Bool,
        isDigging: Bool,
        shadedBackLayer: Bool,
        into base: inout PixelGrid
    ) {
        let legColor = shadedBackLayer ? breed.coatPrimary.darkened(0.76) : breed.coatPrimary
        let pawColor = shadedBackLayer ? breed.coatSecondary.darkened(0.82) : breed.coatSecondary

        var rearDX = shadedBackLayer ? 3 : 1
        var frontDX = torsoW - (shadedBackLayer ? 2 : 4)
        var rearLift = 0
        var frontLift = 0

        if isAirborne {
            rearDX -= 2
            frontDX += 2
            rearLift = 1
            frontLift = -1
        } else if isSkid {
            rearDX += 2
            frontDX += 3
        } else if isGallop {
            switch frame {
            case 0: rearDX -= 2; frontDX += 2
            case 1: rearDX -= 1; frontDX += 3; rearLift = 1; frontLift = 1
            case 2: rearDX += 2; frontDX -= 2; rearLift = 1
            default: rearDX += 1; frontDX += 0
            }
        } else {
            switch frame {
            case 0: rearDX -= 1; frontDX += 1
            case 1: frontLift = 1
            case 2: rearDX += 1; frontDX -= 1
            default: rearLift = 1
            }
        }

        if isDigging && !shadedBackLayer {
            frontDX += (frame % 2 == 0) ? 2 : 0
            frontLift = (frame % 2 == 0) ? 1 : 0
        }

        let rh = max(2, legH - rearLift)
        let fh = max(2, legH - frontLift)

        base.fillRect(x: bodyLeft + rearDX, y: rearBottomY, w: 2, h: rh, color: legColor)
        base.set(bodyLeft + rearDX + 1, rearBottomY + rh - 1, pawColor)

        base.fillRect(x: bodyLeft + frontDX, y: frontBottomY, w: 2, h: fh, color: legColor)
        base.set(bodyLeft + frontDX + 1, frontBottomY + fh - 1, pawColor)
    }

    private func drawTail(
        breed: DogBreed,
        anchorX: Int,
        anchorY: Int,
        wagFrame: Int,
        into base: inout PixelGrid
    ) {
        let wag = (wagFrame % 2 == 0) ? -1 : 1
        switch breed.tailStyle {
        case .fluffyNub:
            // Cute Corgi fluffy peach-butt puff!
            base.fillRect(x: anchorX - 2, y: anchorY + 1 + (wag > 0 ? 0 : -1), w: 3, h: 3, color: breed.coatSecondary)
        case .curledDonut:
            // Shiba curled donut tail resting over back
            base.fillRect(x: anchorX - 2, y: anchorY - 3, w: 4, h: 4, color: breed.coatPrimary)
            base.fillRect(x: anchorX - 1, y: anchorY - 4, w: 2, h: 2, color: breed.coatSecondary)
            base.set(anchorX, anchorY - 2, nil) // Center donut hole
        case .longProud:
            // Dachshund proud diagonal tail
            for i in 0..<5 {
                base.fillRect(x: anchorX - 1 - i, y: anchorY - i / 2 + (i > 2 ? wag : 0), w: 2, h: 2, color: breed.coatPrimary)
            }
        case .athleticWhip:
            // Dalmatian white tail with a spot
            for i in 0..<5 {
                let c = (i == 3) ? (breed.spotColor ?? breed.coatPrimary) : breed.coatPrimary
                base.fillRect(x: anchorX - 1 - i, y: anchorY - i / 2 + (i >= 2 ? wag : 0), w: 2, h: 2, color: c)
            }
        case .tinyCurl:
            base.fillRect(x: anchorX - 2, y: anchorY - 2 + (wag > 0 ? 0 : 1), w: 3, h: 3, color: breed.coatPrimary.darkened(0.88))
        case .featheredPlume:
            for i in 0..<5 {
                base.fillRect(x: anchorX - 1 - i, y: anchorY - i / 2 + (i >= 2 ? wag : 0), w: 3, h: 3, color: breed.saddleColor ?? breed.coatPrimary)
            }
        case .whiteTipBrush:
            for i in 0..<5 {
                let c = (i >= 3) ? PixelColor.hex(0xFFFFFF) : breed.coatPrimary
                base.fillRect(x: anchorX - 1 - i, y: anchorY - i / 2 + (i >= 2 ? wag : 0), w: 2, h: 3, color: c)
            }
        case .pomPom:
            base.fillRect(x: anchorX - 2, y: anchorY - 1, w: 2, h: 2, color: breed.coatPrimary)
            base.fillRect(x: anchorX - 5, y: anchorY - 3 + wag, w: 3, h: 3, color: breed.coatSecondary)
        }
    }

    private func drawHead(
        breed: DogBreed,
        hx: Int,
        hy: Int,
        earBounce: Int,
        expression: DogExpression,
        mouthOpen: Bool,
        heldItem: HeldItem,
        accessory: HeadAccessory,
        into base: inout PixelGrid,
        detail: inout PixelGrid
    ) {
        let headW = breed.hasShortSnout ? 8 : 9
        let headH = 8

        // Cranium
        base.fillRoundedRect(x: hx, y: hy, w: headW, h: headH, color: breed.coatPrimary)

        // Breed facial markings
        if breed.hasWhiteBlaze {
            base.fillRect(x: hx + headW - 2, y: hy + 2, w: 2, h: 2, color: breed.coatSecondary)
        }
        if breed == .shiba || breed.hasHuskyMask {
            base.fillRect(x: hx + 4, y: hy + 4, w: 5, h: 4, color: breed.coatSecondary)
            detail.set(hx + 5, hy + 1, breed.coatSecondary)
        }
        if breed == .dachshund || breed == .germanShepherd {
            detail.set(hx + 5, hy + 1, breed.coatSecondary)
        }
        if let rust = breed.rustTanAccent {
            detail.set(hx + 5, hy + 1, rust)
            base.fillRect(x: hx + 4, y: hy + 5, w: 3, h: 2, color: rust)
        }
        if breed.hasPoodleFluff {
            base.fillRect(x: hx + 2, y: hy - 2, w: 5, h: 2, color: breed.coatSecondary)
        }

        // Snout & Jaws
        let snoutLen: Int
        switch breed {
        case .pug, .frenchBulldog: snoutLen = 2
        case .dachshund, .germanShepherd: snoutLen = 5
        default: snoutLen = 4
        }

        let snoutX = hx + headW - 1
        let snoutY = hy + 3

        if expression == .howling {
            // Snout pointed upward for "Awooo!"
            base.fillRect(x: hx + 5, y: hy - 2, w: 4, h: 4, color: breed.snoutColor)
            detail.set(hx + 8, hy - 2, noseColor)
            detail.fillRect(x: hx + 7, y: hy, w: 2, h: 2, color: mouthInside)
        } else if mouthOpen || expression == .fierceSnap {
            // Upper jaw lifted, lower jaw dropped wide with pixel fangs!
            base.fillRect(x: snoutX, y: snoutY - 1, w: snoutLen, h: 3, color: breed.snoutColor)
            base.fillRect(x: snoutX, y: snoutY + 3, w: max(2, snoutLen - 1), h: 2, color: breed.snoutColor)
            detail.fillRect(x: snoutX, y: snoutY + 2, w: max(2, snoutLen - 1), h: 2, color: mouthInside)
            detail.set(snoutX + snoutLen - 1, snoutY - 1, noseColor)
            if expression == .fierceSnap {
                // Sharp white pixel teeth!
                detail.set(snoutX + 1, snoutY + 2, fangWhite)
                if snoutLen >= 4 {
                    detail.set(snoutX + 3, snoutY + 2, fangWhite)
                }
                detail.set(snoutX + 2, snoutY + 3, fangWhite)
            }
        } else {
            // Normal cute snout
            base.fillRect(x: snoutX, y: snoutY, w: snoutLen, h: 4, color: breed.snoutColor)
            detail.set(snoutX + snoutLen - 1, snoutY, noseColor)

            // Happy panting tongue when panting/happy & not holding an item
            if expression == .panting && heldItem == .none {
                base.fillRect(x: snoutX + 1, y: snoutY + 4, w: 2, h: 2, color: tonguePink)
                detail.fillRect(x: snoutX + 1, y: snoutY + 3, w: 2, h: 2, color: tonguePink)
            }
        }

        // Pug dark mask around eyes/muzzle
        if breed.hasDarkMask {
            base.fillRect(x: hx + 5, y: hy + 2, w: 4, h: 5, color: breed.snoutColor)
            detail.set(hx + 8, hy + 3, noseColor)
        }

        // Ears
        drawEars(breed: breed, headX: hx, headY: hy, bounce: earBounce, into: &base, detail: &detail)

        // Eyes
        drawEyes(expression: expression, eyeX: hx + 5, eyeY: hy + 2, breed: breed, into: &detail)

        // Glasses / Accessories
        switch accessory {
        case .none:
            break
        case .nerdGlasses:
            let gx = hx + 4
            let gy2 = hy + 2
            detail.fillRect(x: gx, y: gy2, w: 5, h: 3, color: .hex(0x0F172A))
            detail.fillRect(x: gx + 1, y: gy2 + 1, w: 2, h: 1, color: .hex(0x38BDF8))
            detail.set(gx + 4, gy2 + 1, .hex(0xBAE6FD))
            detail.set(gx - 1, gy2 + 1, .hex(0x0F172A))
        case .sunglasses:
            let gx = hx + 3
            let gy2 = hy + 2
            detail.fillRect(x: gx, y: gy2, w: 6, h: 2, color: .hex(0x111827))
            detail.fillRect(x: gx + 2, y: gy2 + 2, w: 4, h: 1, color: .hex(0x111827))
            detail.set(gx + 3, gy2, .hex(0xF8FAFC))
        }

        // Mouth-held item
        if heldItem != .none {
            drawHeldItem(heldItem, mouthX: snoutX + snoutLen - 1, mouthY: snoutY + 3, into: &base, detail: &detail)
        }
    }

    private func drawEars(
        breed: DogBreed,
        headX: Int,
        headY: Int,
        bounce: Int,
        into base: inout PixelGrid,
        detail: inout PixelGrid
    ) {
        switch breed.earStyle {
        case .pointyLarge:
            // Tall Corgi radar ears!
            base.fillRect(x: headX + 1, y: headY - 4 + bounce, w: 3, h: 5, color: breed.earColor)
            base.set(headX + 2, headY - 5 + bounce, breed.earColor)
            detail.fillRect(x: headX + 2, y: headY - 3 + bounce, w: 1, h: 2, color: innerEarPink)
            // Back ear peek
            base.fillRect(x: headX + 5, y: headY - 3 + bounce, w: 2, h: 3, color: breed.earColor.darkened(0.85))
        case .pointyFox:
            // Crisp Shiba triangle ears
            base.fillRect(x: headX + 1, y: headY - 3 + bounce, w: 3, h: 4, color: breed.earColor)
            base.set(headX + 2, headY - 4 + bounce, breed.earColor)
            detail.set(headX + 2, headY - 2 + bounce, breed.coatSecondary)
            base.fillRect(x: headX + 5, y: headY - 3 + bounce, w: 2, h: 3, color: breed.earColor.darkened(0.85))
        case .floppyLong:
            // Long velvety Dachshund ear hanging down cheek
            base.fillRoundedRect(x: headX, y: headY + 1 + bounce, w: 4, h: 7, color: breed.earColor)
        case .floppySpotted:
            // Dalmatian black-spotted floppy ear
            base.fillRoundedRect(x: headX + 1, y: headY + bounce, w: 4, h: 6, color: breed.earColor)
            detail.set(headX + 2, headY + 2 + bounce, breed.coatPrimary)
        case .foldedSmall:
            base.fillRect(x: headX + 1, y: headY - 1 + bounce, w: 3, h: 4, color: breed.earColor)
        case .batRounded:
            base.fillRoundedRect(x: headX + 1, y: headY - 4 + bounce, w: 4, h: 5, color: breed.earColor)
            detail.fillRect(x: headX + 2, y: headY - 2 + bounce, w: 2, h: 2, color: innerEarPink)
            base.fillRect(x: headX + 5, y: headY - 3 + bounce, w: 2, h: 3, color: breed.earColor.darkened(0.85))
        case .floppySilky:
            base.fillRoundedRect(x: headX + 1, y: headY + 1 + bounce, w: 4, h: 6, color: breed.earColor)
        case .poodleFluff:
            base.fillRoundedRect(x: headX, y: headY + 1 + bounce, w: 4, h: 6, color: breed.earColor)
        case .tippedCollie:
            base.fillRect(x: headX + 1, y: headY - 3 + bounce, w: 3, h: 4, color: breed.earColor)
            base.set(headX + 3, headY - 3 + bounce, breed.coatSecondary)
        }
    }

    private func drawEyes(
        expression: DogExpression,
        eyeX: Int,
        eyeY: Int,
        breed: DogBreed,
        into detail: inout PixelGrid
    ) {
        switch expression {
        case .sleepy, .howling:
            detail.set(eyeX, eyeY + 1, eyeDark)
            detail.set(eyeX + 1, eyeY + 1, eyeDark)
        case .fierceSnap, .angryBark:
            detail.set(eyeX - 1, eyeY - 1, eyeDark)
            detail.set(eyeX, eyeY, eyeDark)
            detail.set(eyeX + 1, eyeY, eyeDark)
            detail.set(eyeX + 1, eyeY + 1, eyeDark)
            detail.set(eyeX, eyeY + 1, eyeShine)
        case .dizzy:
            detail.set(eyeX, eyeY, .hex(0xFACC15))
            detail.set(eyeX + 1, eyeY + 1, eyeDark)
            detail.set(eyeX + 1, eyeY, eyeDark)
            detail.set(eyeX, eyeY + 1, .hex(0xFACC15))
        case .surprised:
            detail.fillRect(x: eyeX, y: eyeY, w: 2, h: 3, color: eyeShine)
            detail.set(eyeX + 1, eyeY + 1, eyeDark)
        case .happy, .panting:
            if let iris = breed.eyeIrisColor {
                detail.fillRect(x: eyeX, y: eyeY, w: 2, h: 2, color: iris)
                detail.set(eyeX + 1, eyeY + 1, eyeDark)
                detail.set(eyeX, eyeY, eyeShine)
            } else {
                detail.fillRect(x: eyeX, y: eyeY, w: 2, h: 2, color: eyeDark)
                detail.set(eyeX, eyeY, eyeShine)
            }
        }
    }

    private func drawHeldItem(
        _ item: HeldItem,
        mouthX: Int,
        mouthY: Int,
        into base: inout PixelGrid,
        detail: inout PixelGrid
    ) {
        switch item {
        case .none:
            break
        case .clipboardScroll:
            // Rolled white paper scroll with red ribbon (Cmd+C!)
            base.fillRect(x: mouthX, y: mouthY, w: 6, h: 3, color: .hex(0xF8FAFC))
            detail.fillRect(x: mouthX + 2, y: mouthY, w: 2, h: 3, color: .hex(0xEF4444))
            detail.set(mouthX + 5, mouthY + 1, .hex(0xCBD5E1))
        case .tennisBall:
            base.fillCircle(cx: mouthX + 2, cy: mouthY + 1, radius: 2, color: .hex(0xBEF264))
            detail.set(mouthX + 1, mouthY + 1, .hex(0xFFFFFF))
        case .bone:
            base.fillRect(x: mouthX - 1, y: mouthY, w: 6, h: 2, color: .hex(0xF8FAFC))
            base.fillRect(x: mouthX + 4, y: mouthY - 1, w: 2, h: 4, color: .hex(0xF8FAFC))
        case .treat:
            base.fillRoundedRect(x: mouthX, y: mouthY, w: 5, h: 3, color: .hex(0xC2410C))
            detail.set(mouthX + 2, mouthY + 1, .hex(0xFED7AA))
        case .slipper:
            // Cozy blue slipper carried at night!
            base.fillRoundedRect(x: mouthX, y: mouthY, w: 7, h: 4, color: .hex(0x3B82F6))
            detail.fillRect(x: mouthX + 1, y: mouthY, w: 3, h: 2, color: .hex(0xDBEAFE))
        }
    }
}

// MARK: - Lightweight Pixel Grid Buffer

private struct PixelGrid {
    let width: Int
    let height: Int
    var pixels: [PixelColor?]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        self.pixels = Array(repeating: nil, count: width * height)
    }

    @inline(__always)
    func inBounds(_ x: Int, _ y: Int) -> Bool {
        x >= 0 && x < width && y >= 0 && y < height
    }

    @inline(__always)
    func get(_ x: Int, _ y: Int) -> PixelColor? {
        guard inBounds(x, y) else { return nil }
        return pixels[y * width + x]
    }

    @inline(__always)
    mutating func set(_ x: Int, _ y: Int, _ color: PixelColor?) {
        guard inBounds(x, y) else { return }
        pixels[y * width + x] = color
    }

    func hasAdjacent4(_ x: Int, _ y: Int) -> Bool {
        get(x - 1, y) != nil ||
        get(x + 1, y) != nil ||
        get(x, y - 1) != nil ||
        get(x, y + 1) != nil
    }

    mutating func fillRect(x: Int, y: Int, w: Int, h: Int, color: PixelColor) {
        guard w > 0 && h > 0 else { return }
        for dy in 0..<h {
            for dx in 0..<w {
                set(x + dx, y + dy, color)
            }
        }
    }

    mutating func fillRoundedRect(x: Int, y: Int, w: Int, h: Int, color: PixelColor) {
        guard w > 0 && h > 0 else { return }
        for dy in 0..<h {
            for dx in 0..<w {
                let isCorner = (dx == 0 || dx == w - 1) && (dy == 0 || dy == h - 1)
                if !isCorner || w <= 2 || h <= 2 {
                    set(x + dx, y + dy, color)
                }
            }
        }
    }

    mutating func fillCircle(cx: Int, cy: Int, radius: Int, color: PixelColor) {
        let r2 = radius * radius + radius / 2
        for dy in -radius...radius {
            for dx in -radius...radius {
                if dx * dx + dy * dy <= r2 {
                    set(cx + dx, cy + dy, color)
                }
            }
        }
    }

    func mirroredHorizontally() -> PixelGrid {
        var out = PixelGrid(width: width, height: height)
        for y in 0..<height {
            for x in 0..<width {
                out.set(width - 1 - x, y, get(x, y))
            }
        }
        return out
    }

    func makeCGImage() -> CGImage? {
        var rawBytes = [UInt8](repeating: 0, count: width * height * 4)
        for i in 0..<(width * height) {
            if let c = pixels[i], c.a > 0 {
                let offset = i * 4
                // Premultiplied RGBA
                let alpha = UInt16(c.a)
                rawBytes[offset + 0] = UInt8((UInt16(c.r) * alpha) / 255)
                rawBytes[offset + 1] = UInt8((UInt16(c.g) * alpha) / 255)
                rawBytes[offset + 2] = UInt8((UInt16(c.b) * alpha) / 255)
                rawBytes[offset + 3] = c.a
            }
        }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let provider = CGDataProvider(data: Data(rawBytes) as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo,
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }
}
