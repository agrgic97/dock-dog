import AppKit
import CoreGraphics
import Foundation

public enum SpriteStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case hdVector = "hdVector"
    case retroPixel = "retroPixel"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .hdVector: return "Ultra-Scharf HD (Vektor)"
        case .retroPixel: return "Retro Pixel-Art (Scharf)"
        }
    }
}

@MainActor
public final class DogHDVectorRenderer {
    public static let shared = DogHDVectorRenderer()

    // Logical design space matches DogPixelRenderer aspect ratio (46:40 -> 184:160)
    public static let designWidth: CGFloat = 184
    public static let designHeight: CGFloat = 160
    public static let groundY: CGFloat = 20 // Matches 5/40 bottom margin from pixel renderer!

    // 4x internal raster density -> 736 x 640 physical pixels for razor-sharp Retina rendering at any scale!
    private static let rasterScale: Int = 4

    private var spriteCache: [DogSpriteKey: CGImage] = [:]
    private var toyCache: [ToyKind: CGImage] = [:]

    private let inkR: CGFloat = 0.13
    private let inkG: CGFloat = 0.085
    private let inkB: CGFloat = 0.065
    private let baseStroke: CGFloat = 3.3

    private init() {}

    public func image(for key: DogSpriteKey) -> CGImage? {
        if let cached = spriteCache[key] {
            return cached
        }

        let pw = Int(Self.designWidth) * Self.rasterScale
        let ph = Int(Self.designHeight) * Self.rasterScale
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let ctx = CGContext(
            data: nil,
            width: pw,
            height: ph,
            bitsPerComponent: 8,
            bytesPerRow: pw * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        ctx.scaleBy(x: CGFloat(Self.rasterScale), y: CGFloat(Self.rasterScale))

        // Draw contact shadow before horizontal flip (symmetric, grounded)
        drawContactShadow(ctx: ctx, key: key)

        if key.facingLeft {
            ctx.translateBy(x: Self.designWidth, y: 0)
            ctx.scaleBy(x: -1, y: 1)
        }

        drawDog(ctx: ctx, key: key)

        guard let cg = ctx.makeImage() else { return nil }
        if spriteCache.count > 450 {
            spriteCache.removeAll(keepingCapacity: true)
        }
        spriteCache[key] = cg
        return cg
    }

    public func toyImage(for kind: ToyKind) -> CGImage? {
        if let cached = toyCache[kind] { return cached }
        let px = 128
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: px,
            height: px,
            bitsPerComponent: 8,
            bytesPerRow: px * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.scaleBy(x: 2.0, y: 2.0) // 64x64 logical units

        switch kind {
        case .tennisBall:
            let ballRect = CGRect(x: 12, y: 12, width: 40, height: 40)
            fillAndStrokeEllipse(ctx, rect: ballRect, fill: .hex(0xBEF264), shade: .hex(0x84CC16), strokeWidth: 3.4)
            // Crisp white curved tennis seams
            ctx.saveGState()
            ctx.addEllipse(in: ballRect.insetBy(dx: 1.5, dy: 1.5))
            ctx.clip()
            setStroke(ctx, .hex(0xFFFFFF), width: 3.0)
            ctx.strokeEllipse(in: CGRect(x: -6, y: 16, width: 30, height: 32))
            ctx.strokeEllipse(in: CGRect(x: 40, y: 16, width: 30, height: 32))
            ctx.restoreGState()
            setInkStroke(ctx, width: 3.4)
            ctx.strokeEllipse(in: ballRect)

        case .bone:
            let boneWhite = PixelColor.hex(0xF8FAFC)
            let boneShade = PixelColor.hex(0xCBD5E1)
            let p = CGMutablePath()
            p.addRoundedRect(in: CGRect(x: 16, y: 25, width: 32, height: 14), cornerWidth: 5, cornerHeight: 5)
            p.addEllipse(in: CGRect(x: 8, y: 29, width: 15, height: 15))
            p.addEllipse(in: CGRect(x: 8, y: 20, width: 15, height: 15))
            p.addEllipse(in: CGRect(x: 41, y: 29, width: 15, height: 15))
            p.addEllipse(in: CGRect(x: 41, y: 20, width: 15, height: 15))
            setFill(ctx, boneWhite)
            ctx.addPath(p)
            ctx.fillPath()
            // Subtle bottom highlight/shade
            ctx.saveGState()
            ctx.addPath(p)
            ctx.clip()
            setFill(ctx, boneShade)
            ctx.fill(CGRect(x: 6, y: 18, width: 52, height: 10))
            ctx.restoreGState()
            // Crisp outer silhouette outline using CGContext transparency layer
            drawOutlinedBone(ctx: ctx)

        case .treat:
            let rect = CGRect(x: 11, y: 18, width: 42, height: 28)
            let path = CGPath(roundedRect: rect, cornerWidth: 11, cornerHeight: 11, transform: nil)
            setFill(ctx, .hex(0xC2410C))
            ctx.addPath(path)
            ctx.fillPath()
            setFill(ctx, .hex(0xEA580C))
            ctx.fillEllipse(in: CGRect(x: 15, y: 23, width: 32, height: 19))
            // Marble bone center
            fillAndStrokeEllipse(ctx, rect: CGRect(x: 27, y: 27, width: 11, height: 11), fill: .hex(0xFFF7ED), shade: nil, strokeWidth: 2.2)
            setInkStroke(ctx, width: 3.4)
            ctx.addPath(path)
            ctx.strokePath()
        }

        guard let cg = ctx.makeImage() else { return nil }
        toyCache[kind] = cg
        return cg
    }

    private func drawOutlinedBone(ctx: CGContext) {
        let boneWhite = PixelColor.hex(0xFFFFFF)
        let boneShade = PixelColor.hex(0xDCE4EE)
        let knobs = [
            CGRect(x: 9, y: 30, width: 14, height: 14),
            CGRect(x: 9, y: 20, width: 14, height: 14),
            CGRect(x: 41, y: 30, width: 14, height: 14),
            CGRect(x: 41, y: 20, width: 14, height: 14)
        ]
        let shaft = CGRect(x: 16, y: 25, width: 32, height: 14)

        // Pass 1: thick ink stroke behind everything -> unified clean outer outline!
        setInkStroke(ctx, width: 6.8)
        for k in knobs { ctx.strokeEllipse(in: k) }
        ctx.stroke(shaft)

        // Pass 2: crisp white interior + subtle bottom shading
        setFill(ctx, boneShade)
        for k in knobs { ctx.fillEllipse(in: k) }
        ctx.fill(shaft)

        setFill(ctx, boneWhite)
        for k in knobs { ctx.fillEllipse(in: k.offsetBy(dx: 0, dy: 1.5).insetBy(dx: 0.5, dy: 1.0)) }
        ctx.fill(CGRect(x: 16, y: 28, width: 32, height: 10))
    }

    // MARK: - Shadow & Pose Dispatch

    private func drawContactShadow(ctx: CGContext, key: DogSpriteKey) {
        switch key.pose {
        case .leap, .dangling:
            return
        default:
            let w = CGFloat(key.breed.torsoLength) * 4.2 + 16
            let rect = CGRect(x: 90 - w * 0.5, y: Self.groundY - 5, width: w, height: 8)
            ctx.setFillColor(red: 0.06, green: 0.08, blue: 0.12, alpha: 0.24)
            ctx.fillEllipse(in: rect)
        }
    }

    private func drawDog(ctx: CGContext, key: DogSpriteKey) {
        switch key.pose {
        case .sleep(let breathFrame):
            drawSleepingDog(ctx: ctx, key: key, breathFrame: breathFrame)
        case .bellyRub(let kickFrame):
            drawBellyRubDog(ctx: ctx, key: key, kickFrame: kickFrame)
        case .dangling(let swingFrame):
            drawDanglingDog(ctx: ctx, key: key, swingFrame: swingFrame)
        case .sit(let wagFrame):
            drawSittingDog(ctx: ctx, key: key, wagFrame: wagFrame, headBobY: 0)
        case .groove(let frame):
            let bob: CGFloat = (frame % 2 == 0) ? 3.5 : -2.5
            drawSittingDog(ctx: ctx, key: key, wagFrame: frame, headBobY: bob)
        default:
            drawStandingOrActionDog(ctx: ctx, key: key)
        }
    }

    // MARK: - Standing / Walking / Running / Crouching / Leaping

    private func drawStandingOrActionDog(ctx: CGContext, key: DogSpriteKey) {
        let breed = key.breed
        let gy = Self.groundY

        let torsoW = CGFloat(breed.torsoLength) * 4.0
        let torsoH = CGFloat(breed.torsoHeight) * 4.0
        let legH = CGFloat(breed.legLength) * 3.8 + 3.0

        var centerX: CGFloat = 84
        var bodyBob: CGFloat = 0
        var frontLiftY: CGFloat = 0
        var rearLiftY: CGFloat = 0
        var earBounce: CGFloat = 0
        var wagFrame = 0
        var legPhase = 0
        var isGallop = false
        var isAirborne = false
        var mouthOpen = false
        var sniffDrop: CGFloat = 0

        switch key.pose {
        case .walk(let frame):
            legPhase = frame % 4
            wagFrame = frame
            bodyBob = (legPhase % 2 == 0) ? 0 : 2.5
            earBounce = (legPhase % 2 == 0) ? 0 : 1.5
        case .run(let frame):
            legPhase = frame % 4
            wagFrame = frame
            isGallop = true
            bodyBob = (legPhase == 1 || legPhase == 2) ? 6.0 : 1.0
            earBounce = (legPhase % 2 == 0) ? 2.5 : -2.0
        case .crouch(let wf):
            frontLiftY = -10.0
            rearLiftY = 4.0
            wagFrame = wf
            earBounce = -2.0
        case .leap(let open):
            isAirborne = true
            bodyBob = 16.0
            frontLiftY = 9.0
            rearLiftY = -5.0
            earBounce = 3.0
            mouthOpen = open
        case .sniffDig(let frame):
            sniffDrop = 16.0 + CGFloat(frame % 2) * 2.5
            frontLiftY = -6.0
            wagFrame = frame
            legPhase = frame % 4
        case .dizzy(let frame):
            bodyBob = (frame % 2 == 0) ? 0 : -2.5
            centerX += (frame % 2 == 0) ? -3.0 : 3.0
            wagFrame = frame
        case .skid:
            rearLiftY = -6.0
            frontLiftY = 3.0
        default:
            break
        }

        if key.expression == .angryBark || key.expression == .fierceSnap {
            mouthOpen = mouthOpen || (key.expression == .angryBark)
        }

        let bodyLeft = centerX - torsoW * 0.5
        let rearBottomY = gy + legH + bodyBob + rearLiftY
        let frontBottomY = gy + legH + bodyBob + frontLiftY
        let isDigging: Bool = { if case .sniffDig = key.pose { return true }; return false }()

        // 1. Tail behind body
        drawTail(
            ctx: ctx,
            breed: breed,
            anchorX: bodyLeft + 4,
            anchorY: rearBottomY + torsoH * 0.72,
            wagFrame: wagFrame
        )

        // 2. Back-layer legs (darker shaded)
        drawLegPair(
            ctx: ctx,
            breed: breed,
            rearHip: CGPoint(x: bodyLeft + 13, y: rearBottomY + 4),
            frontShoulder: CGPoint(x: bodyLeft + torsoW - 9, y: frontBottomY + 4),
            legH: legH,
            phase: (legPhase + 2) % 4,
            isGallop: isGallop,
            isAirborne: isAirborne,
            isSkid: key.pose == .skid,
            isDigging: isDigging,
            isBackLayer: true
        )

        // 3. Torso Capsule (angled smoothly between rear and front!)
        drawTorso(
            ctx: ctx,
            breed: breed,
            leftX: bodyLeft,
            width: torsoW,
            height: torsoH,
            rearBottomY: rearBottomY,
            frontBottomY: frontBottomY
        )

        // 4. Front-layer legs
        drawLegPair(
            ctx: ctx,
            breed: breed,
            rearHip: CGPoint(x: bodyLeft + 7, y: rearBottomY + 4),
            frontShoulder: CGPoint(x: bodyLeft + torsoW - 14, y: frontBottomY + 4),
            legH: legH,
            phase: legPhase,
            isGallop: isGallop,
            isAirborne: isAirborne,
            isSkid: key.pose == .skid,
            isDigging: isDigging,
            isBackLayer: false
        )

        // 5. Collar & Shiny Gold Medal
        let neckCenter = CGPoint(
            x: bodyLeft + torsoW - 10 + (sniffDrop > 0 ? 5 : 0),
            y: frontBottomY + torsoH - 2 - sniffDrop * 0.45
        )
        drawCollar(ctx: ctx, breed: breed, center: neckCenter, width: 22, angle: -0.18)

        // 6. Expressive Head
        let headOrigin = CGPoint(
            x: bodyLeft + torsoW - 20 + (sniffDrop > 0 ? 8 : 0),
            y: frontBottomY + torsoH - 2 - sniffDrop
        )
        drawHead(
            ctx: ctx,
            breed: breed,
            origin: headOrigin,
            earBounce: earBounce,
            expression: key.expression,
            mouthOpen: mouthOpen,
            heldItem: key.heldItem,
            accessory: key.accessory
        )
    }

    // MARK: - Sitting / Grooving / Howling

    private func drawSittingDog(ctx: CGContext, key: DogSpriteKey, wagFrame: Int, headBobY: CGFloat) {
        let breed = key.breed
        let gy = Self.groundY
        let rumpX: CGFloat = 68

        // Tail behind rump
        drawTail(ctx: ctx, breed: breed, anchorX: rumpX + 2, anchorY: gy + 16, wagFrame: wagFrame)

        // Back hind paw
        drawPawCapsule(ctx: ctx, rect: CGRect(x: rumpX + 12, y: gy, width: 18, height: 9), color: breed.coatSecondary.darkened(0.88))

        // Seated angled body
        ctx.saveGState()
        ctx.translateBy(x: rumpX + 18, y: gy + 24)
        ctx.rotate(by: 0.52)
        let bodyRect = CGRect(x: -24, y: -14, width: 48, height: 30)
        let bodyPath = CGPath(roundedRect: bodyRect, cornerWidth: 14, cornerHeight: 14, transform: nil)
        setFill(ctx, breed.coatPrimary)
        ctx.addPath(bodyPath)
        ctx.fillPath()

        ctx.saveGState()
        ctx.addPath(bodyPath)
        ctx.clip()
        // Chest & belly highlight
        setFill(ctx, breed.coatSecondary)
        ctx.fillEllipse(in: CGRect(x: -6, y: -18, width: 34, height: 20))
        if let spot = breed.spotColor {
            setFill(ctx, spot)
            ctx.fillEllipse(in: CGRect(x: -14, y: 0, width: 9, height: 8))
            ctx.fillEllipse(in: CGRect(x: 2, y: 4, width: 8, height: 7))
        }
        ctx.restoreGState()

        setInkStroke(ctx)
        ctx.addPath(bodyPath)
        ctx.strokePath()
        ctx.restoreGState()

        // Planted front legs
        let frontLegRect = CGRect(x: rumpX + 24, y: gy, width: 11, height: 24)
        fillAndStrokeRoundedRect(ctx, rect: frontLegRect, radius: 5, fill: breed.coatPrimary, strokeWidth: baseStroke)
        drawPawCapsule(ctx: ctx, rect: CGRect(x: rumpX + 24, y: gy, width: 14, height: 8), color: breed.coatSecondary)

        // Hind paw resting in front of rump
        drawPawCapsule(ctx: ctx, rect: CGRect(x: rumpX + 6, y: gy, width: 16, height: 9), color: breed.coatSecondary)

        // Collar
        drawCollar(ctx: ctx, breed: breed, center: CGPoint(x: rumpX + 26, y: gy + 44), width: 23, angle: -0.1)

        // Head
        let howlLift: CGFloat = (key.expression == .howling) ? 6.0 : 0
        drawHead(
            ctx: ctx,
            breed: breed,
            origin: CGPoint(x: rumpX + 12, y: gy + 45 + headBobY + howlLift),
            earBounce: headBobY * 0.5,
            expression: key.expression,
            mouthOpen: key.expression == .howling || key.expression == .angryBark || key.expression == .fierceSnap,
            heldItem: key.heldItem,
            accessory: key.accessory
        )
    }

    // MARK: - Sleeping Donut Dog

    private func drawSleepingDog(ctx: CGContext, key: DogSpriteKey, breathFrame: Int) {
        let breed = key.breed
        let gy = Self.groundY
        let breath: CGFloat = (breathFrame % 2 == 0) ? 0 : 2.8
        let bodyW = CGFloat(max(13, breed.torsoLength)) * 4.1
        let bodyH: CGFloat = 28 + breath
        let leftX = 90 - bodyW * 0.5

        // Curled tail tucked on left
        fillAndStrokeEllipse(
            ctx,
            rect: CGRect(x: leftX - 8, y: gy + 4, width: 18, height: 16),
            fill: breed.coatPrimary.lightened(1.06),
            shade: nil,
            strokeWidth: baseStroke
        )

        // Cozy sleeping bean torso
        let bodyRect = CGRect(x: leftX, y: gy, width: bodyW, height: bodyH)
        let bodyPath = CGPath(roundedRect: bodyRect, cornerWidth: 14, cornerHeight: 14, transform: nil)
        setFill(ctx, breed.coatPrimary)
        ctx.addPath(bodyPath)
        ctx.fillPath()

        ctx.saveGState()
        ctx.addPath(bodyPath)
        ctx.clip()
        setFill(ctx, breed.coatSecondary)
        ctx.fillEllipse(in: CGRect(x: leftX + 8, y: gy - 6, width: bodyW - 16, height: 15))
        if let spot = breed.spotColor {
            setFill(ctx, spot)
            ctx.fillEllipse(in: CGRect(x: leftX + 14, y: gy + 13, width: 10, height: 9))
            ctx.fillEllipse(in: CGRect(x: leftX + 30, y: gy + 9, width: 8, height: 8))
        }
        ctx.restoreGState()

        setInkStroke(ctx)
        ctx.addPath(bodyPath)
        ctx.strokePath()

        // Tucked head resting low on paws
        drawHead(
            ctx: ctx,
            breed: breed,
            origin: CGPoint(x: leftX + bodyW - 24, y: gy + 2),
            earBounce: -2,
            expression: .sleepy,
            mouthOpen: false,
            heldItem: key.heldItem,
            accessory: .none
        )
    }

    // MARK: - Belly Rub (Upside Down!)

    private func drawBellyRubDog(ctx: CGContext, key: DogSpriteKey, kickFrame: Int) {
        let breed = key.breed
        let gy = Self.groundY
        let w = CGFloat(breed.torsoLength) * 4.0 + 4
        let leftX = 86 - w * 0.5

        // Wagging tail
        let tailY = gy + 12 + (kickFrame % 2 == 0 ? 3 : -2)
        fillAndStrokeRoundedRect(ctx, rect: CGRect(x: leftX - 12, y: tailY, width: 16, height: 9), radius: 4.5, fill: breed.coatPrimary, strokeWidth: baseStroke)

        // 4 kicking little paws in the air!
        let kA: CGFloat = (kickFrame % 2 == 0) ? 7 : 0
        let kB: CGFloat = (kickFrame % 2 == 0) ? 0 : 7
        fillAndStrokeRoundedRect(ctx, rect: CGRect(x: leftX + 8, y: gy + 20 + kA, width: 9, height: 16), radius: 4.5, fill: breed.coatPrimary.darkened(0.86), strokeWidth: baseStroke)
        fillAndStrokeRoundedRect(ctx, rect: CGRect(x: leftX + 20, y: gy + 20 + kB, width: 9, height: 16), radius: 4.5, fill: breed.coatSecondary, strokeWidth: baseStroke)
        fillAndStrokeRoundedRect(ctx, rect: CGRect(x: leftX + w - 24, y: gy + 19, width: 9, height: 15), radius: 4.5, fill: breed.coatPrimary.darkened(0.86), strokeWidth: baseStroke)
        fillAndStrokeRoundedRect(ctx, rect: CGRect(x: leftX + w - 13, y: gy + 18 + kA * 0.5, width: 9, height: 15), radius: 4.5, fill: breed.coatSecondary, strokeWidth: baseStroke)

        // Rounded back on Dock, soft tummy facing UP!
        let bodyRect = CGRect(x: leftX, y: gy, width: w, height: 27)
        let bodyPath = CGPath(roundedRect: bodyRect, cornerWidth: 13.5, cornerHeight: 13.5, transform: nil)
        setFill(ctx, breed.coatPrimary)
        ctx.addPath(bodyPath)
        ctx.fillPath()

        ctx.saveGState()
        ctx.addPath(bodyPath)
        ctx.clip()
        setFill(ctx, breed.coatSecondary)
        ctx.fillEllipse(in: CGRect(x: leftX + 6, y: gy + 12, width: w - 12, height: 20))
        ctx.restoreGState()

        setInkStroke(ctx)
        ctx.addPath(bodyPath)
        ctx.strokePath()

        // Blissful head on right with happy curved eye & rosy cheek!
        let hx = leftX + w - 10
        let hy = gy + 3
        let headRect = CGRect(x: hx, y: hy, width: 32, height: 29)
        fillAndStrokeRoundedRect(ctx, rect: headRect, radius: 13, fill: breed.coatPrimary, strokeWidth: baseStroke)
        fillAndStrokeRoundedRect(ctx, rect: CGRect(x: hx + 22, y: hy + 10, width: 15, height: 13), radius: 6, fill: breed.snoutColor, strokeWidth: baseStroke)
        fillAndStrokeEllipse(ctx, rect: CGRect(x: hx + 33, y: hy + 17, width: 6, height: 5), fill: .hex(0x1C1412), shade: nil, strokeWidth: 1.5)

        // Lolling happy tongue
        fillAndStrokeRoundedRect(ctx, rect: CGRect(x: hx + 25, y: hy + 2, width: 8, height: 10), radius: 4, fill: .hex(0xFB7185), strokeWidth: 2.4)

        // Happy "^" arch eye + blush
        ctx.setFillColor(red: 0.98, green: 0.45, blue: 0.55, alpha: 0.45)
        ctx.fillEllipse(in: CGRect(x: hx + 13, y: hy + 10, width: 8, height: 5))
        setInkStroke(ctx, width: 2.8)
        ctx.addArc(center: CGPoint(x: hx + 18, y: hy + 16), radius: 4.2, startAngle: 0.2, endAngle: .pi - 0.2, clockwise: false)
        ctx.strokePath()
    }

    // MARK: - Dangling Dog (Picked up by Mouse)

    private func drawDanglingDog(ctx: CGContext, key: DogSpriteKey, swingFrame: Int) {
        let breed = key.breed
        let sway: CGFloat = (swingFrame % 2 == 0) ? -3.5 : 3.5
        let cx: CGFloat = 92 + sway

        let bodyH = min(54, CGFloat(breed.torsoLength) * 3.8)
        let bodyRect = CGRect(x: cx - 16, y: 40, width: 32, height: bodyH)

        // Dangling hind legs at bottom
        fillAndStrokeRoundedRect(ctx, rect: CGRect(x: cx - 12 + sway * 0.6, y: 20, width: 9, height: 24), radius: 4.5, fill: breed.coatPrimary.darkened(0.85), strokeWidth: baseStroke)
        fillAndStrokeRoundedRect(ctx, rect: CGRect(x: cx + 3 - sway * 0.6, y: 20, width: 9, height: 24), radius: 4.5, fill: breed.coatSecondary, strokeWidth: baseStroke)

        // Tail drooping
        fillAndStrokeRoundedRect(ctx, rect: CGRect(x: cx - 25, y: 38, width: 13, height: 9), radius: 4.5, fill: breed.coatPrimary, strokeWidth: baseStroke)

        // Vertical hanging torso
        let path = CGPath(roundedRect: bodyRect, cornerWidth: 14, cornerHeight: 14, transform: nil)
        setFill(ctx, breed.coatPrimary)
        ctx.addPath(path)
        ctx.fillPath()
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        setFill(ctx, breed.coatSecondary)
        ctx.fillEllipse(in: CGRect(x: cx, y: 44, width: 18, height: bodyH - 8))
        if let spot = breed.spotColor {
            setFill(ctx, spot)
            ctx.fillEllipse(in: CGRect(x: cx - 10, y: 55, width: 9, height: 9))
            ctx.fillEllipse(in: cx - 6, y: 72, w: 8, h: 8)
        }
        ctx.restoreGState()
        setInkStroke(ctx)
        ctx.addPath(path)
        ctx.strokePath()

        // Little front arms hanging forward
        fillAndStrokeRoundedRect(ctx, rect: CGRect(x: cx + 9, y: 40 + bodyH - 22, width: 12, height: 16), radius: 5, fill: breed.coatSecondary, strokeWidth: baseStroke)

        // Collar & Head at top
        drawCollar(ctx: ctx, breed: breed, center: CGPoint(x: cx, y: 40 + bodyH), width: 24, angle: 0)
        drawHead(
            ctx: ctx,
            breed: breed,
            origin: CGPoint(x: cx - 14, y: 42 + bodyH),
            earBounce: -3,
            expression: .surprised,
            mouthOpen: false,
            heldItem: .none,
            accessory: key.accessory
        )
    }

    // MARK: - Anatomy Building Blocks

    private func drawTorso(
        ctx: CGContext,
        breed: DogBreed,
        leftX: CGFloat,
        width: CGFloat,
        height: CGFloat,
        rearBottomY: CGFloat,
        frontBottomY: CGFloat
    ) {
        let midSlope = frontBottomY - rearBottomY
        let path = CGMutablePath()
        let r = min(height * 0.48, 15.0)

        // Smooth sloped bean/capsule path
        path.move(to: CGPoint(x: leftX + r, y: rearBottomY))
        path.addLine(to: CGPoint(x: leftX + width - r, y: frontBottomY))
        path.addArc(
            center: CGPoint(x: leftX + width - r, y: frontBottomY + height * 0.5),
            radius: height * 0.5,
            startAngle: -.pi * 0.5,
            endAngle: .pi * 0.5,
            clockwise: false
        )
        path.addLine(to: CGPoint(x: leftX + r, y: rearBottomY + height))
        path.addArc(
            center: CGPoint(x: leftX + r, y: rearBottomY + height * 0.5),
            radius: height * 0.5,
            startAngle: .pi * 0.5,
            endAngle: -.pi * 0.5,
            clockwise: false
        )
        path.closeSubpath()

        setFill(ctx, breed.coatPrimary)
        ctx.addPath(path)
        ctx.fillPath()

        // Interior cel-shading, belly markings & spots
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()

        // Warm top rim highlight
        setFill(ctx, breed.coatPrimary.lightened(1.10))
        ctx.fill(CGRect(x: leftX, y: max(rearBottomY, frontBottomY) + height - 6, width: width, height: 10))

        // Belly coatSecondary band along bottom
        let bellyPath = CGMutablePath()
        bellyPath.move(to: CGPoint(x: leftX + 8, y: rearBottomY - 4))
        bellyPath.addLine(to: CGPoint(x: leftX + width - 4, y: frontBottomY - 4))
        bellyPath.addLine(to: CGPoint(x: leftX + width - 4, y: frontBottomY + 8))
        bellyPath.addLine(to: CGPoint(x: leftX + 8, y: rearBottomY + 8))
        bellyPath.closeSubpath()
        setFill(ctx, breed.coatSecondary)
        ctx.addPath(bellyPath)
        ctx.fillPath()

        // Fluffy chest bib for Corgi, Shiba, Husky, Frenchie, Bernese, Golden & Collie shawl
        if breed.hasCollieShawl {
            setFill(ctx, breed.coatSecondary)
            ctx.fillEllipse(in: CGRect(x: leftX + width - 22, y: frontBottomY - 2, width: 24, height: height + 4))
        } else if breed == .corgi || breed == .shiba || breed == .husky || breed == .frenchBulldog || breed == .bernese || breed == .goldenRetriever {
            setFill(ctx, breed.coatSecondary)
            ctx.fillEllipse(in: CGRect(x: leftX + width - 16, y: frontBottomY + 1, width: 20, height: height - 4))
        }

        // German Shepherd dark back saddle blanket!
        if let saddle = breed.saddleColor {
            setFill(ctx, saddle)
            ctx.fillEllipse(in: CGRect(x: leftX + 8, y: rearBottomY + midSlope * 0.4 + height * 0.36, width: width * 0.62, height: height * 0.72))
        }

        // Bernese rust-tan chest trim
        if let rust = breed.rustTanAccent {
            setFill(ctx, rust)
            ctx.fillEllipse(in: CGRect(x: leftX + width - 20, y: frontBottomY + 2, width: 8, height: 10))
        }

        // Dalmatian organic spots
        if let spot = breed.spotColor {
            setFill(ctx, spot)
            ctx.fillEllipse(in: CGRect(x: leftX + 12, y: rearBottomY + height * 0.45, width: 10, height: 9))
            ctx.fillEllipse(in: CGRect(x: leftX + width * 0.48, y: rearBottomY + midSlope * 0.5 + height * 0.28, width: 12, height: 9))
            ctx.fillEllipse(in: CGRect(x: leftX + width * 0.72, y: frontBottomY + height * 0.55, width: 8, height: 8))
        }

        ctx.restoreGState()

        setInkStroke(ctx)
        ctx.addPath(path)
        ctx.strokePath()
    }

    private func drawLegPair(
        ctx: CGContext,
        breed: DogBreed,
        rearHip: CGPoint,
        frontShoulder: CGPoint,
        legH: CGFloat,
        phase: Int,
        isGallop: Bool,
        isAirborne: Bool,
        isSkid: Bool,
        isDigging: Bool,
        isBackLayer: Bool
    ) {
        let legColor = isBackLayer ? breed.coatPrimary.darkened(0.76) : breed.coatPrimary
        let baseSock = breed.rustTanAccent ?? breed.coatSecondary
        let sockColor = isBackLayer ? baseSock.darkened(0.80) : baseSock

        var rearAngle: CGFloat = 0
        var frontAngle: CGFloat = 0

        if isAirborne {
            rearAngle = -0.52
            frontAngle = 0.58
        } else if isSkid {
            rearAngle = 0.35
            frontAngle = 0.48
        } else if isGallop {
            switch phase {
            case 0: rearAngle = -0.45; frontAngle = 0.48
            case 1: rearAngle = -0.20; frontAngle = 0.58
            case 2: rearAngle = 0.42; frontAngle = -0.38
            default: rearAngle = 0.18; frontAngle = -0.12
            }
        } else {
            switch phase {
            case 0: rearAngle = -0.24; frontAngle = 0.24
            case 1: rearAngle = 0.0; frontAngle = 0.15
            case 2: rearAngle = 0.24; frontAngle = -0.24
            default: rearAngle = -0.12; frontAngle = 0.0
            }
        }

        if isDigging && !isBackLayer {
            frontAngle = (phase % 2 == 0) ? 0.52 : 0.10
        }

        drawSingleLeg(ctx: ctx, hip: rearHip, length: legH, angle: rearAngle, coat: legColor, sock: sockColor)
        drawSingleLeg(ctx: ctx, hip: frontShoulder, length: legH, angle: frontAngle, coat: legColor, sock: sockColor)
    }

    private func drawSingleLeg(
        ctx: CGContext,
        hip: CGPoint,
        length: CGFloat,
        angle: CGFloat,
        coat: PixelColor,
        sock: PixelColor
    ) {
        ctx.saveGState()
        ctx.translateBy(x: hip.x, y: hip.y)
        ctx.rotate(by: angle)

        let w: CGFloat = 9.5
        let rect = CGRect(x: -w * 0.5, y: -length, width: w, height: length + 3)
        let path = CGPath(roundedRect: rect, cornerWidth: 4.7, cornerHeight: 4.7, transform: nil)

        setFill(ctx, coat)
        ctx.addPath(path)
        ctx.fillPath()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        setFill(ctx, sock)
        ctx.fill(CGRect(x: -w, y: -length - 1, width: w * 2, height: 6.0))
        ctx.restoreGState()

        setInkStroke(ctx, width: 3.0)
        ctx.addPath(path)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawPawCapsule(ctx: CGContext, rect: CGRect, color: PixelColor) {
        fillAndStrokeRoundedRect(ctx, rect: rect, radius: rect.height * 0.5, fill: color, strokeWidth: 3.0)
    }

    private func drawTail(ctx: CGContext, breed: DogBreed, anchorX: CGFloat, anchorY: CGFloat, wagFrame: Int) {
        let wagAngle: CGFloat = (wagFrame % 2 == 0) ? 0.22 : -0.14
        ctx.saveGState()
        ctx.translateBy(x: anchorX, y: anchorY)
        ctx.rotate(by: wagAngle)

        switch breed.tailStyle {
        case .fluffyNub:
            fillAndStrokeEllipse(ctx, rect: CGRect(x: -11, y: -6, width: 15, height: 14), fill: breed.coatSecondary, shade: nil, strokeWidth: baseStroke)
        case .curledDonut:
            fillAndStrokeEllipse(ctx, rect: CGRect(x: -11, y: -2, width: 19, height: 19), fill: breed.coatPrimary, shade: breed.coatSecondary, strokeWidth: baseStroke)
            fillAndStrokeEllipse(ctx, rect: CGRect(x: -5, y: 4, width: 7, height: 7), fill: breed.coatSecondary, shade: nil, strokeWidth: 2.4)
        case .longProud:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: 2, y: -2))
            p.addQuadCurve(to: CGPoint(x: -18, y: 12), control: CGPoint(x: -10, y: 0))
            setInkStroke(ctx, width: 10.5)
            ctx.addPath(p)
            ctx.strokePath()
            setStroke(ctx, breed.coatPrimary, width: 4.5)
            ctx.addPath(p)
            ctx.strokePath()
        case .athleticWhip:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: 2, y: -2))
            p.addQuadCurve(to: CGPoint(x: -19, y: 13), control: CGPoint(x: -10, y: 1))
            setInkStroke(ctx, width: 10.5)
            ctx.addPath(p)
            ctx.strokePath()
            setStroke(ctx, breed.coatPrimary, width: 4.5)
            ctx.addPath(p)
            ctx.strokePath()
            if let spot = breed.spotColor {
                setFill(ctx, spot)
                ctx.fillEllipse(in: CGRect(x: -12, y: 3, width: 4.5, height: 4.5))
            }
        case .tinyCurl:
            fillAndStrokeEllipse(ctx, rect: CGRect(x: -10, y: 0, width: 13, height: 13), fill: breed.coatPrimary.darkened(0.88), shade: nil, strokeWidth: baseStroke)
        case .featheredPlume:
            // Thick, flowing bushy plume tail (Golden, Shepherd, Husky)
            let p = CGMutablePath()
            p.move(to: CGPoint(x: 3, y: -2))
            p.addQuadCurve(to: CGPoint(x: -21, y: 14), control: CGPoint(x: -12, y: -4))
            setInkStroke(ctx, width: 14.0)
            ctx.addPath(p)
            ctx.strokePath()
            setStroke(ctx, breed.saddleColor ?? breed.coatPrimary, width: 8.0)
            ctx.addPath(p)
            ctx.strokePath()
            setStroke(ctx, breed.coatSecondary, width: 3.0)
            ctx.move(to: CGPoint(x: -4, y: -2))
            ctx.addQuadCurve(to: CGPoint(x: -20, y: 12), control: CGPoint(x: -13, y: -3))
            ctx.strokePath()
        case .whiteTipBrush:
            // Bushy herding/mountain tail with bright white lantern tip!
            let p = CGMutablePath()
            p.move(to: CGPoint(x: 3, y: -2))
            p.addQuadCurve(to: CGPoint(x: -20, y: 13), control: CGPoint(x: -11, y: -2))
            setInkStroke(ctx, width: 13.5)
            ctx.addPath(p)
            ctx.strokePath()
            setStroke(ctx, breed.coatPrimary, width: 7.5)
            ctx.addPath(p)
            ctx.strokePath()
            fillAndStrokeEllipse(ctx, rect: CGRect(x: -24, y: 8, width: 10, height: 10), fill: .hex(0xFFFFFF), shade: nil, strokeWidth: 2.6)
        case .pomPom:
            // Poodle tail stem + fluffy round pom-pom ball!
            setInkStroke(ctx, width: 7.5)
            ctx.move(to: CGPoint(x: 2, y: -1))
            ctx.addLine(to: CGPoint(x: -11, y: 9))
            ctx.strokePath()
            setStroke(ctx, breed.coatPrimary, width: 3.0)
            ctx.move(to: CGPoint(x: 2, y: -1))
            ctx.addLine(to: CGPoint(x: -11, y: 9))
            ctx.strokePath()
            fillAndStrokeEllipse(ctx, rect: CGRect(x: -19, y: 4, width: 14, height: 14), fill: breed.coatSecondary, shade: nil, strokeWidth: baseStroke)
        }
        ctx.restoreGState()
    }

    private func drawCollar(ctx: CGContext, breed: DogBreed, center: CGPoint, width: CGFloat, angle: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: angle)
        let rect = CGRect(x: -width * 0.5, y: -4, width: width, height: 8)
        fillAndStrokeRoundedRect(ctx, rect: rect, radius: 4, fill: breed.collarColor, strokeWidth: 2.8)
        // Golden ID tag hanging on front of collar!
        fillAndStrokeEllipse(ctx, rect: CGRect(x: width * 0.5 - 5, y: -8, width: 8.5, height: 8.5), fill: .hex(0xFBBF24), shade: .hex(0xF59E0B), strokeWidth: 2.2)
        ctx.restoreGState()
    }

    // MARK: - Expressive HD Head, Ears, Eyes, Snout & Accessories

    private func drawHead(
        ctx: CGContext,
        breed: DogBreed,
        origin: CGPoint,
        earBounce: CGFloat,
        expression: DogExpression,
        mouthOpen: Bool,
        heldItem: HeldItem,
        accessory: HeadAccessory
    ) {
        let headW: CGFloat = breed.hasShortSnout ? 33 : 36
        let headH: CGFloat = 32
        let hx = origin.x
        let hy = origin.y

        // 1. Far-side ear (behind cranium)
        drawFarEar(ctx: ctx, breed: breed, hx: hx, hy: hy, headW: headW, headH: headH, bounce: earBounce)

        // 2. Cranium
        let headRect = CGRect(x: hx, y: hy, width: headW, height: headH)
        let headPath = CGPath(roundedRect: headRect, cornerWidth: 14.5, cornerHeight: 14.5, transform: nil)
        setFill(ctx, breed.coatPrimary)
        ctx.addPath(headPath)
        ctx.fillPath()

        // Interior head markings
        ctx.saveGState()
        ctx.addPath(headPath)
        ctx.clip()

        // Subtle crown highlight
        setFill(ctx, breed.coatPrimary.lightened(1.10))
        ctx.fillEllipse(in: CGRect(x: hx + 4, y: hy + headH - 7, width: headW - 8, height: 10))

        if breed == .shiba {
            // Cream Shiba urajiro cheek & eyebrow dot
            setFill(ctx, breed.coatSecondary)
            ctx.fillEllipse(in: CGRect(x: hx + 15, y: hy - 4, width: 24, height: 18))
            ctx.fillEllipse(in: CGRect(x: hx + 19, y: hy + 23, width: 5.5, height: 3.8))
        } else if breed.hasHuskyMask {
            // Arctic Husky white mask & cheek + twin snow brow markings!
            setFill(ctx, breed.coatSecondary)
            ctx.fillEllipse(in: CGRect(x: hx + 13, y: hy - 3, width: 26, height: 22))
            ctx.fillEllipse(in: CGRect(x: hx + 18, y: hy + 21, width: 7, height: 5))
        } else if breed == .corgi || breed == .borderCollie {
            // White forehead blaze & cheek trim
            setFill(ctx, breed.coatSecondary)
            ctx.fillEllipse(in: CGRect(x: hx + 18, y: hy - 3, width: 20, height: 15))
            ctx.fillRoundedRect(in: CGRect(x: hx + headW - 8, y: hy + 12, width: 9, height: 15), radius: 3.5)
        } else if breed == .bernese {
            // Tricolor Bernese white blaze + rust-tan cheek & eyebrow spot!
            setFill(ctx, breed.coatSecondary)
            ctx.fillRoundedRect(in: CGRect(x: hx + headW - 7, y: hy + 11, width: 8, height: 16), radius: 3)
            if let rust = breed.rustTanAccent {
                setFill(ctx, rust)
                ctx.fillEllipse(in: CGRect(x: hx + 14, y: hy + 3, width: 14, height: 11))
                ctx.fillEllipse(in: CGRect(x: hx + 19, y: hy + 23, width: 6, height: 4.2))
            }
        } else if breed == .dachshund || breed == .germanShepherd {
            // Tan eyebrow dot
            setFill(ctx, breed.coatSecondary)
            ctx.fillEllipse(in: CGRect(x: hx + 19, y: hy + 23, width: 5.5, height: 3.8))
        } else if breed.hasDarkMask {
            // Dark Pug / Frenchie mask
            setFill(ctx, breed.snoutColor)
            ctx.fillEllipse(in: CGRect(x: hx + 17, y: hy + 3, width: 20, height: 22))
        }
        ctx.restoreGState()

        setInkStroke(ctx)
        ctx.addPath(headPath)
        ctx.strokePath()

        // Fluffy Poodle topknot crown curls on top of head!
        if breed.hasPoodleFluff {
            fillAndStrokeEllipse(ctx, rect: CGRect(x: hx + 6, y: hy + headH - 6, width: 14, height: 12), fill: breed.coatSecondary, shade: nil, strokeWidth: 2.8)
            fillAndStrokeEllipse(ctx, rect: CGRect(x: hx + 15, y: hy + headH - 5, width: 15, height: 13), fill: breed.coatPrimary, shade: nil, strokeWidth: 2.8)
        }

        if breed == .pug {
            // Tiny cute Pug wrinkle arc on forehead
            setInkStroke(ctx, width: 2.0)
            ctx.addArc(center: CGPoint(x: hx + 25, y: hy + 25), radius: 4, startAngle: 0.3, endAngle: .pi - 0.3, clockwise: false)
            ctx.strokePath()
        }

        // 3. Snout, Jaws, Nose, Tongue & Fangs!
        drawSnoutAndMouth(
            ctx: ctx,
            breed: breed,
            hx: hx,
            hy: hy,
            headW: headW,
            headH: headH,
            expression: expression,
            mouthOpen: mouthOpen,
            heldItem: heldItem
        )

        // 4. Near-side ear (in front of cranium for 3D depth!)
        drawNearEar(ctx: ctx, breed: breed, hx: hx, hy: hy, headW: headW, headH: headH, bounce: earBounce)

        // 5. Expressive Eyes
        drawEye(
            ctx: ctx,
            expression: expression,
            breed: breed,
            center: CGPoint(x: hx + headW - 11, y: hy + 19)
        )

        // 6. Glasses / Accessories
        drawAccessory(ctx: ctx, accessory: accessory, eyeCenter: CGPoint(x: hx + headW - 11, y: hy + 19))
    }

    private func drawSnoutAndMouth(
        ctx: CGContext,
        breed: DogBreed,
        hx: CGFloat,
        hy: CGFloat,
        headW: CGFloat,
        headH: CGFloat,
        expression: DogExpression,
        mouthOpen: Bool,
        heldItem: HeldItem
    ) {
        let snoutLen: CGFloat
        switch breed {
        case .pug, .frenchBulldog: snoutLen = 8
        case .dachshund, .germanShepherd: snoutLen = 18
        default: snoutLen = 14
        }

        let sx = hx + headW - 6
        let sy = hy + 6

        if expression == .howling {
            // Tilted upward howling snout ("Awooo!")
            ctx.saveGState()
            ctx.translateBy(x: hx + headW - 10, y: hy + headH - 4)
            ctx.rotate(by: 0.72)
            fillAndStrokeRoundedRect(ctx, rect: CGRect(x: 0, y: -6, width: 16, height: 13), radius: 6, fill: breed.snoutColor, strokeWidth: baseStroke)
            fillAndStrokeEllipse(ctx, rect: CGRect(x: 12, y: 1, width: 6, height: 5), fill: .hex(0x1C1412), shade: nil, strokeWidth: 1.5)
            fillAndStrokeEllipse(ctx, rect: CGRect(x: 8, y: -6, width: 6, height: 6), fill: .hex(0x7F1D3A), shade: nil, strokeWidth: 2.0)
            ctx.restoreGState()
            return
        }

        if mouthOpen || expression == .fierceSnap {
            // Wide-open snapping jaws with crimson mouth & sharp white fangs!
            let jawLen = max(12, snoutLen + 3)

            // Lower jaw angled down
            ctx.saveGState()
            ctx.translateBy(x: sx, y: sy + 4)
            ctx.rotate(by: -0.28)
            fillAndStrokeRoundedRect(ctx, rect: CGRect(x: 0, y: -4, width: jawLen - 1, height: 9), radius: 4.5, fill: breed.snoutColor, strokeWidth: baseStroke)
            ctx.restoreGState()

            // Dark mouth cavity
            fillAndStrokeRoundedRect(ctx, rect: CGRect(x: sx + 1, y: sy + 3, width: jawLen - 3, height: 10), radius: 4, fill: .hex(0x7F1D3A), strokeWidth: 2.2)

            // Upper snout lifted
            fillAndStrokeRoundedRect(ctx, rect: CGRect(x: sx, y: sy + 9, width: jawLen, height: 11), radius: 5.5, fill: breed.snoutColor, strokeWidth: baseStroke)

            // Sharp white cartoon fangs!
            if expression == .fierceSnap || expression == .angryBark {
                drawFangTriangle(ctx: ctx, tip: CGPoint(x: sx + 6, y: sy + 5), baseY: sy + 10, width: 4.5)
                if jawLen >= 14 {
                    drawFangTriangle(ctx: ctx, tip: CGPoint(x: sx + jawLen - 4, y: sy + 5), baseY: sy + 10, width: 4.5)
                }
                drawFangTriangle(ctx: ctx, tip: CGPoint(x: sx + 9, y: sy + 7), baseY: sy + 2.5, width: 4.0)
            }

            // Shiny wet nose at tip of upper jaw
            drawShinyNose(ctx: ctx, at: CGPoint(x: sx + jawLen - 2, y: sy + 16))
        } else {
            // Happy panting tongue peeking below snout
            if expression == .panting && heldItem == .none {
                let tongueRect = CGRect(x: sx + 4, y: sy - 5, width: 8.5, height: 11)
                fillAndStrokeRoundedRect(ctx, rect: tongueRect, radius: 4.2, fill: .hex(0xFB7185), strokeWidth: 2.6)
                // Subtle tongue center line
                setStroke(ctx, .hex(0xE11D48), width: 1.5)
                ctx.move(to: CGPoint(x: sx + 8.2, y: sy + 3))
                ctx.addLine(to: CGPoint(x: sx + 8.2, y: sy - 2))
                ctx.strokePath()
            }

            // Closed cute snout
            let snoutRect = CGRect(x: sx, y: sy + 2, width: snoutLen + 5, height: 14)
            fillAndStrokeRoundedRect(ctx, rect: snoutRect, radius: 7, fill: breed.snoutColor, strokeWidth: baseStroke)

            // Cute smile curve
            setInkStroke(ctx, width: 2.2)
            ctx.addArc(center: CGPoint(x: sx + 5, y: sy + 7), radius: 3.5, startAngle: -.pi * 0.85, endAngle: -.pi * 0.15, clockwise: false)
            ctx.strokePath()

            // Shiny wet nose
            drawShinyNose(ctx: ctx, at: CGPoint(x: sx + snoutLen + 2, y: sy + 12))
        }

        // Held item in mouth!
        if heldItem != .none {
            drawHeldItem(ctx: ctx, item: heldItem, at: CGPoint(x: sx + snoutLen + 3, y: sy + 3))
        }
    }

    private func drawShinyNose(ctx: CGContext, at pt: CGPoint) {
        let r = CGRect(x: pt.x - 4, y: pt.y - 3, width: 7.5, height: 6.0)
        fillAndStrokeEllipse(ctx, rect: r, fill: .hex(0x181210), shade: nil, strokeWidth: 1.8)
        setFill(ctx, .hex(0xFFFFFF))
        ctx.fillEllipse(in: CGRect(x: pt.x - 2.2, y: pt.y + 0.3, width: 2.5, height: 1.6))
    }

    private func drawFangTriangle(ctx: CGContext, tip: CGPoint, baseY: CGFloat, width: CGFloat) {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: tip.x - width * 0.5, y: baseY))
        p.addLine(to: tip)
        p.addLine(to: CGPoint(x: tip.x + width * 0.5, y: baseY))
        p.closeSubpath()
        setFill(ctx, .hex(0xFFFFFF))
        ctx.addPath(p)
        ctx.fillPath()
        setInkStroke(ctx, width: 1.6)
        ctx.addPath(p)
        ctx.strokePath()
    }

    private func drawFarEar(ctx: CGContext, breed: DogBreed, hx: CGFloat, hy: CGFloat, headW: CGFloat, headH: CGFloat, bounce: CGFloat) {
        switch breed.earStyle {
        case .pointyLarge, .pointyFox, .tippedCollie:
            let earH: CGFloat = (breed.earStyle == .pointyLarge) ? 16 : 13
            drawPointedEar(
                ctx: ctx,
                baseCenter: CGPoint(x: hx + headW - 10, y: hy + headH - 3),
                width: 11,
                height: earH + bounce * 0.5,
                tilt: -0.18,
                outer: breed.earColor.darkened(0.84),
                inner: nil
            )
        case .batRounded:
            ctx.saveGState()
            ctx.translateBy(x: hx + headW - 9, y: hy + headH - 3)
            ctx.rotate(by: -0.22)
            fillAndStrokeRoundedRect(ctx, rect: CGRect(x: -5.5, y: -2, width: 11, height: 17), radius: 5.5, fill: breed.earColor.darkened(0.85), strokeWidth: baseStroke)
            ctx.restoreGState()
        default:
            break
        }
    }

    private func drawNearEar(ctx: CGContext, breed: DogBreed, hx: CGFloat, hy: CGFloat, headW: CGFloat, headH: CGFloat, bounce: CGFloat) {
        switch breed.earStyle {
        case .pointyLarge:
            drawPointedEar(
                ctx: ctx,
                baseCenter: CGPoint(x: hx + 10, y: hy + headH - 3),
                width: 14,
                height: 19 + bounce,
                tilt: 0.12,
                outer: breed.earColor,
                inner: .hex(0xF4978E)
            )
        case .pointyFox:
            drawPointedEar(
                ctx: ctx,
                baseCenter: CGPoint(x: hx + 10, y: hy + headH - 3),
                width: 13,
                height: 15 + bounce,
                tilt: 0.08,
                outer: breed.earColor,
                inner: breed.coatSecondary
            )
        case .batRounded:
            // Tall, wide rounded French Bulldog bat ear!
            ctx.saveGState()
            ctx.translateBy(x: hx + 10, y: hy + headH - 3)
            ctx.rotate(by: 0.14)
            fillAndStrokeRoundedRect(ctx, rect: CGRect(x: -7, y: -2, width: 14, height: 20 + bounce * 0.5), radius: 7, fill: breed.earColor, strokeWidth: baseStroke)
            setFill(ctx, .hex(0xF4978E))
            ctx.fillRoundedRect(in: CGRect(x: -3.5, y: 1, width: 7, height: 12), radius: 3.5)
            ctx.restoreGState()
        case .tippedCollie:
            // Perked Collie ear with cute folded tip!
            drawPointedEar(
                ctx: ctx,
                baseCenter: CGPoint(x: hx + 10, y: hy + headH - 3),
                width: 13,
                height: 15 + bounce,
                tilt: 0.12,
                outer: breed.earColor,
                inner: .hex(0xF4978E)
            )
            fillAndStrokeRoundedRect(ctx, rect: CGRect(x: hx + 5, y: hy + headH + 8 + bounce, width: 10, height: 6), radius: 3, fill: breed.earColor, strokeWidth: 2.4)
        case .floppyLong:
            ctx.saveGState()
            ctx.translateBy(x: hx + 9, y: hy + headH - 6)
            ctx.rotate(by: 0.15 + bounce * 0.03)
            fillAndStrokeRoundedRect(ctx, rect: CGRect(x: -7, y: -24, width: 15, height: 26), radius: 7.5, fill: breed.earColor, strokeWidth: baseStroke)
            ctx.restoreGState()
        case .floppySilky:
            ctx.saveGState()
            ctx.translateBy(x: hx + 9, y: hy + headH - 4)
            ctx.rotate(by: 0.20 + bounce * 0.03)
            fillAndStrokeRoundedRect(ctx, rect: CGRect(x: -7, y: -20, width: 14.5, height: 22), radius: 7.2, fill: breed.earColor, strokeWidth: baseStroke)
            ctx.restoreGState()
        case .poodleFluff:
            // Curly cloud ear puffs!
            let ey = hy + headH - 18 + bounce * 0.4
            fillAndStrokeEllipse(ctx, rect: CGRect(x: hx + 1, y: ey + 6, width: 14, height: 14), fill: breed.earColor, shade: nil, strokeWidth: 2.8)
            fillAndStrokeEllipse(ctx, rect: CGRect(x: hx + 2, y: ey - 2, width: 15, height: 14), fill: breed.earColor, shade: nil, strokeWidth: 2.8)
        case .floppySpotted:
            ctx.saveGState()
            ctx.translateBy(x: hx + 10, y: hy + headH - 4)
            ctx.rotate(by: 0.18 + bounce * 0.03)
            let er = CGRect(x: -7, y: -21, width: 15, height: 23)
            fillAndStrokeRoundedRect(ctx, rect: er, radius: 7.5, fill: breed.earColor, strokeWidth: baseStroke)
            setFill(ctx, breed.coatPrimary)
            ctx.fillEllipse(in: CGRect(x: -2, y: -13, width: 5, height: 5))
            ctx.restoreGState()
        case .foldedSmall:
            ctx.saveGState()
            ctx.translateBy(x: hx + 9, y: hy + headH - 2)
            ctx.rotate(by: 0.25)
            fillAndStrokeRoundedRect(ctx, rect: CGRect(x: -6, y: -12, width: 13, height: 14), radius: 6, fill: breed.earColor, strokeWidth: baseStroke)
            ctx.restoreGState()
        }
    }

    private func drawPointedEar(
        ctx: CGContext,
        baseCenter: CGPoint,
        width: CGFloat,
        height: CGFloat,
        tilt: CGFloat,
        outer: PixelColor,
        inner: PixelColor?
    ) {
        ctx.saveGState()
        ctx.translateBy(x: baseCenter.x, y: baseCenter.y)
        ctx.rotate(by: tilt)

        let p = CGMutablePath()
        p.move(to: CGPoint(x: -width * 0.5, y: -2))
        p.addQuadCurve(to: CGPoint(x: 0, y: height), control: CGPoint(x: -width * 0.45, y: height * 0.65))
        p.addQuadCurve(to: CGPoint(x: width * 0.5, y: -2), control: CGPoint(x: width * 0.45, y: height * 0.65))
        p.closeSubpath()

        setFill(ctx, outer)
        ctx.addPath(p)
        ctx.fillPath()

        if let inner {
            let ip = CGMutablePath()
            ip.move(to: CGPoint(x: -width * 0.24, y: 0))
            ip.addQuadCurve(to: CGPoint(x: 0, y: height * 0.68), control: CGPoint(x: -width * 0.22, y: height * 0.45))
            ip.addQuadCurve(to: CGPoint(x: width * 0.24, y: 0), control: CGPoint(x: width * 0.22, y: height * 0.45))
            ip.closeSubpath()
            setFill(ctx, inner)
            ctx.addPath(ip)
            ctx.fillPath()
        }

        setInkStroke(ctx, width: baseStroke)
        ctx.addPath(p)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawEye(ctx: CGContext, expression: DogExpression, breed: DogBreed, center: CGPoint) {
        switch expression {
        case .sleepy, .howling:
            setInkStroke(ctx, width: 2.8)
            ctx.addArc(center: CGPoint(x: center.x, y: center.y + 1), radius: 4.2, startAngle: .pi * 1.15, endAngle: .pi * 1.85, clockwise: false)
            ctx.strokePath()

        case .dizzy:
            // Crisp spiral eye!
            fillAndStrokeEllipse(ctx, rect: CGRect(x: center.x - 5.5, y: center.y - 5.5, width: 11, height: 11), fill: .hex(0xFEF9C3), shade: nil, strokeWidth: 2.4)
            setInkStroke(ctx, width: 2.0)
            ctx.move(to: CGPoint(x: center.x - 3, y: center.y - 3))
            ctx.addLine(to: CGPoint(x: center.x + 3, y: center.y + 3))
            ctx.move(to: CGPoint(x: center.x + 3, y: center.y - 3))
            ctx.addLine(to: CGPoint(x: center.x - 3, y: center.y + 3))
            ctx.strokePath()

        case .surprised:
            fillAndStrokeEllipse(ctx, rect: CGRect(x: center.x - 5.5, y: center.y - 5.5, width: 11, height: 11), fill: .hex(0xFFFFFF), shade: nil, strokeWidth: 2.5)
            setFill(ctx, .hex(0x181210))
            ctx.fillEllipse(in: CGRect(x: center.x - 2.2, y: center.y - 2.2, width: 5.0, height: 5.0))

        case .fierceSnap, .angryBark:
            let r: CGFloat = 4.6
            setFill(ctx, .hex(0x181210))
            ctx.fillEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            setFill(ctx, .hex(0xFFFFFF))
            ctx.fillEllipse(in: CGRect(x: center.x - 2.2, y: center.y + 0.6, width: 3.0, height: 3.0))
            // Fierce angled brow line!
            setInkStroke(ctx, width: 3.2)
            ctx.move(to: CGPoint(x: center.x - 5.5, y: center.y + 6.0))
            ctx.addLine(to: CGPoint(x: center.x + 5.0, y: center.y + 2.2))
            ctx.strokePath()

        case .happy, .panting:
            let r: CGFloat = breed.hasShortSnout ? 5.3 : 4.6
            if breed.hasDarkMask {
                // Subtle white sclera rim so Pug/Frenchie eyes pop against dark mask!
                setFill(ctx, .hex(0xFFFFFF))
                ctx.fillEllipse(in: CGRect(x: center.x - r - 1.0, y: center.y - r - 1.0, width: (r + 1.0) * 2, height: (r + 1.0) * 2))
            }
            if let iris = breed.eyeIrisColor {
                // Piercing Husky ice-blue iris with crisp dark pupil!
                fillAndStrokeEllipse(ctx, rect: CGRect(x: center.x - r - 0.5, y: center.y - r - 0.5, width: (r + 0.5) * 2, height: (r + 0.5) * 2), fill: iris, shade: nil, strokeWidth: 2.0)
                setFill(ctx, .hex(0x181210))
                ctx.fillEllipse(in: CGRect(x: center.x - 2.3, y: center.y - 2.3, width: 4.6, height: 4.6))
            } else {
                setFill(ctx, .hex(0x181210))
                ctx.fillEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            }
            // Double glossy catchlights!
            setFill(ctx, .hex(0xFFFFFF))
            ctx.fillEllipse(in: CGRect(x: center.x - r * 0.48, y: center.y + r * 0.12, width: 3.4, height: 3.4))
            ctx.fillEllipse(in: CGRect(x: center.x + r * 0.18, y: center.y - r * 0.42, width: 1.8, height: 1.8))
        }
    }

    private func drawAccessory(ctx: CGContext, accessory: HeadAccessory, eyeCenter: CGPoint) {
        switch accessory {
        case .none:
            break
        case .nerdGlasses:
            let lensRect = CGRect(x: eyeCenter.x - 7.5, y: eyeCenter.y - 6.5, width: 15, height: 13)
            ctx.setFillColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.50)
            ctx.fillEllipse(in: lensRect)
            setStroke(ctx, .hex(0x0F172A), width: 2.8)
            ctx.strokeEllipse(in: lensRect)
            // Temple arm + glare
            ctx.move(to: CGPoint(x: lensRect.minX, y: eyeCenter.y + 1))
            ctx.addLine(to: CGPoint(x: lensRect.minX - 9, y: eyeCenter.y + 2))
            ctx.strokePath()
            setStroke(ctx, .hex(0xFFFFFF), width: 2.0)
            ctx.move(to: CGPoint(x: eyeCenter.x - 3, y: eyeCenter.y - 2))
            ctx.addLine(to: CGPoint(x: eyeCenter.x + 2, y: eyeCenter.y + 3))
            ctx.strokePath()

        case .sunglasses:
            let shades = CGRect(x: eyeCenter.x - 8, y: eyeCenter.y - 5.5, width: 17, height: 11)
            fillAndStrokeRoundedRect(ctx, rect: shades, radius: 3.5, fill: .hex(0x0F172A), strokeWidth: 2.4)
            setStroke(ctx, .hex(0x0F172A), width: 2.6)
            ctx.move(to: CGPoint(x: shades.minX, y: eyeCenter.y + 2))
            ctx.addLine(to: CGPoint(x: shades.minX - 10, y: eyeCenter.y + 2))
            ctx.strokePath()
            setStroke(ctx, .hex(0xF8FAFC), width: 2.0)
            ctx.move(to: CGPoint(x: eyeCenter.x - 4, y: eyeCenter.y - 2))
            ctx.addLine(to: CGPoint(x: eyeCenter.x + 1, y: eyeCenter.y + 3))
            ctx.strokePath()
        }
    }

    private func drawHeldItem(ctx: CGContext, item: HeldItem, at pt: CGPoint) {
        switch item {
        case .none:
            break
        case .clipboardScroll:
            let r = CGRect(x: pt.x - 2, y: pt.y - 4, width: 22, height: 10)
            fillAndStrokeRoundedRect(ctx, rect: r, radius: 4.5, fill: .hex(0xF8FAFC), strokeWidth: 2.6)
            fillAndStrokeRoundedRect(ctx, rect: CGRect(x: pt.x + 6, y: pt.y - 4.5, width: 5, height: 11), radius: 2, fill: .hex(0xEF4444), strokeWidth: 2.0)
        case .tennisBall:
            fillAndStrokeEllipse(ctx, rect: CGRect(x: pt.x - 1, y: pt.y - 6, width: 16, height: 16), fill: .hex(0xBEF264), shade: .hex(0x84CC16), strokeWidth: 2.6)
        case .bone:
            ctx.saveGState()
            ctx.translateBy(x: pt.x - 6, y: pt.y - 12)
            ctx.scaleBy(x: 0.45, y: 0.45)
            drawOutlinedBone(ctx: ctx)
            ctx.restoreGState()
        case .treat:
            fillAndStrokeRoundedRect(ctx, rect: CGRect(x: pt.x - 1, y: pt.y - 5, width: 18, height: 12), radius: 5, fill: .hex(0xC2410C), strokeWidth: 2.6)
        case .slipper:
            let r = CGRect(x: pt.x - 1, y: pt.y - 7, width: 24, height: 13)
            fillAndStrokeRoundedRect(ctx, rect: r, radius: 6, fill: .hex(0x3B82F6), strokeWidth: 2.6)
            fillAndStrokeEllipse(ctx, rect: CGRect(x: pt.x + 2, y: pt.y - 2, width: 10, height: 6), fill: .hex(0xDBEAFE), shade: nil, strokeWidth: 1.8)
        }
    }

    // MARK: - Drawing Primitives

    private func setFill(_ ctx: CGContext, _ c: PixelColor) {
        ctx.setFillColor(
            red: CGFloat(c.r) / 255.0,
            green: CGFloat(c.g) / 255.0,
            blue: CGFloat(c.b) / 255.0,
            alpha: CGFloat(c.a) / 255.0
        )
    }

    private func setStroke(_ ctx: CGContext, _ c: PixelColor, width: CGFloat) {
        ctx.setStrokeColor(
            red: CGFloat(c.r) / 255.0,
            green: CGFloat(c.g) / 255.0,
            blue: CGFloat(c.b) / 255.0,
            alpha: CGFloat(c.a) / 255.0
        )
        ctx.setLineWidth(width)
    }

    private func setInkStroke(_ ctx: CGContext, width: CGFloat? = nil) {
        ctx.setStrokeColor(red: inkR, green: inkG, blue: inkB, alpha: 1.0)
        ctx.setLineWidth(width ?? baseStroke)
    }

    private func fillAndStrokeRoundedRect(
        _ ctx: CGContext,
        rect: CGRect,
        radius: CGFloat,
        fill: PixelColor,
        strokeWidth: CGFloat
    ) {
        let r = min(radius, min(rect.width, rect.height) * 0.5)
        let path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        setFill(ctx, fill)
        ctx.addPath(path)
        ctx.fillPath()
        setInkStroke(ctx, width: strokeWidth)
        ctx.addPath(path)
        ctx.strokePath()
    }

    private func fillAndStrokeEllipse(
        _ ctx: CGContext,
        rect: CGRect,
        fill: PixelColor,
        shade: PixelColor?,
        strokeWidth: CGFloat
    ) {
        setFill(ctx, fill)
        ctx.fillEllipse(in: rect)
        if let shade {
            ctx.saveGState()
            ctx.addEllipse(in: rect)
            ctx.clip()
            setFill(ctx, shade)
            ctx.fillEllipse(in: rect.offsetBy(dx: 0, dy: -rect.height * 0.35))
            ctx.restoreGState()
        }
        setInkStroke(ctx, width: strokeWidth)
        ctx.strokeEllipse(in: rect)
    }
}

private extension CGContext {
    func fillRoundedRect(in rect: CGRect, radius: CGFloat) {
        let r = min(radius, min(rect.width, rect.height) * 0.5)
        addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
        fillPath()
    }

    func fillEllipse(in x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) {
        fillEllipse(in: CGRect(x: x, y: y, width: w, height: h))
    }
}
