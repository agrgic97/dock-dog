import AppKit
import Combine
import Foundation

public struct PhysicsToy {
    public let id = UUID()
    public let kind: ToyKind
    public var x: CGFloat          // Screen X
    public var yAboveGround: CGFloat
    public var vx: CGFloat
    public var vy: CGFloat
    public var rotation: CGFloat = 0
    public var age: TimeInterval = 0
}

public enum ParticleGlyph: Sendable {
    case heart
    case musicNoteA
    case musicNoteB
    case zzz
    case spark
    case dirt
    case star
    case smoke
    case chompText
}

public struct StageParticle {
    public var x: CGFloat          // Screen X
    public var yAboveGround: CGFloat
    public var vx: CGFloat
    public var vy: CGFloat
    public var life: TimeInterval
    public var maxLife: TimeInterval
    public let glyph: ParticleGlyph
    public let color: NSColor
    public var scale: CGFloat
}

public struct SpeechBubbleState {
    public let text: String
    public var remaining: TimeInterval
    public let totalDuration: TimeInterval
}

public struct DemoWindowTarget {
    public let centerX: CGFloat
    public let bottomYAboveGround: CGFloat
    public let title: String
    public var remaining: TimeInterval
}

@MainActor
public final class DogSimulationController: ObservableObject {
    // MARK: - Published UI State (Settings, Breed, Log)
    @Published public var selectedBreed: DogBreed {
        didSet {
            UserDefaults.standard.set(selectedBreed.rawValue, forKey: "selectedBreed")
            onBreedChanged()
        }
    }

    @Published public var spriteStyle: SpriteStyle {
        didSet {
            UserDefaults.standard.set(spriteStyle.rawValue, forKey: "spriteStyle")
        }
    }

    @Published public var pixelScale: CGFloat {
        didSet { UserDefaults.standard.set(Double(pixelScale), forKey: "pixelScale") }
    }

    @Published public var speedSetting: CGFloat {
        didSet { UserDefaults.standard.set(Double(speedSetting), forKey: "speedSetting") }
    }

    @Published public var showSpeechBubbles: Bool {
        didSet {
            UserDefaults.standard.set(showSpeechBubbles, forKey: "showSpeechBubbles")
            if !showSpeechBubbles { speechBubble = nil }
        }
    }

    @Published public var soundEnabled: Bool {
        didSet {
            UserDefaults.standard.set(soundEnabled, forKey: "soundEnabled")
            SoundSynthesizer.shared.isEnabled = soundEnabled
        }
    }

    @Published public var ghostClickThrough: Bool {
        didSet { UserDefaults.standard.set(ghostClickThrough, forKey: "ghostClickThrough") }
    }

    @Published public var isPaused: Bool = false

    @Published public var enabledScenarios: Set<ScenarioKind> {
        didSet {
            let raw = enabledScenarios.map(\.rawValue)
            UserDefaults.standard.set(raw, forKey: "enabledScenarios")
        }
    }

    @Published public private(set) var activityLog: [ActivityLogEntry] = []

    // MARK: - Live Stage Render State (60 FPS, non-Published for zero UI overhead)
    public private(set) var posX: CGFloat = 600
    public private(set) var yAboveGround: CGFloat = 0
    public private(set) var facingLeft: Bool = false
    public private(set) var squashX: CGFloat = 1.0
    public private(set) var squashY: CGFloat = 1.0
    public private(set) var rotationRadians: CGFloat = 0

    public private(set) var currentPose: DogPose = .walk(frame: 0)
    public private(set) var currentExpression: DogExpression = .happy
    public private(set) var heldItem: HeldItem = .none
    public private(set) var accessory: HeadAccessory = .none

    public private(set) var toys: [PhysicsToy] = []
    public private(set) var particles: [StageParticle] = []
    public private(set) var speechBubble: SpeechBubbleState?
    public private(set) var demoWindowTarget: DemoWindowTarget?
    public private(set) var showHungryBowl: Bool = false

    public var onFrameUpdated: (() -> Void)?
    public var onOpenControlCenterRequested: (() -> Void)?

    public let monitor = DockAndSystemMonitor()

    // Internal physics & behavior state
    private enum BehaviorState {
        case patrol(targetX: CGFloat, pauseTimer: TimeInterval)
        case sitting(remaining: TimeInterval)
        case sleeping
        case bellyRub(remaining: TimeInterval)
        case dragged
        case fallingFromDrag
        case windowSnapApproach(owner: String, targetX: CGFloat, snapHeight: CGFloat)
        case windowSnapCoil(owner: String, targetX: CGFloat, snapHeight: CGFloat, timer: TimeInterval)
        case windowSnapLeap(owner: String, snapHeight: CGFloat, hasChomped: Bool)
        case windowChase(owner: String, targetX: CGFloat, remaining: TimeInterval)
        case zoomies(remaining: TimeInterval, nextWaypointX: CGFloat)
        case fetchingToy
        case carryingPrize(remaining: TimeInterval, targetX: CGFloat)
        case timedAction(kind: TimedActionKind, remaining: TimeInterval, total: TimeInterval)
        case backflip(progress: TimeInterval)
    }

    private enum TimedActionKind {
        case greetApp
        case howl
        case barkMailman
        case coderInspect
        case finderDig
        case musicGroove
        case turboType
        case dizzyRoll
        case photobombPose
        case spaceSkid(vx: CGFloat)
        case hungryWhine
    }

    private var state: BehaviorState = .patrol(targetX: 720, pauseTimer: 0)
    private var vx: CGFloat = 0
    private var vy: CGFloat = 0
    private var animClock: TimeInterval = 0
    private var particleEmitAccumulator: TimeInterval = 0
    private var heldItemTimer: TimeInterval = 0
    private var accessoryTimer: TimeInterval = 0
    private var lastScenarioTriggerTime: [ScenarioKind: Date] = [:]
    private var frameTimer: Timer?
    private var lastTickTimestamp: TimeInterval = ProcessInfo.processInfo.systemUptime

    // Mouse petting tracker
    private var lastHoverMousePoint: CGPoint?
    private var petStrokeDistance: CGFloat = 0

    public init() {
        let defaults = UserDefaults.standard
        if let rawBreed = defaults.string(forKey: "selectedBreed"),
           let b = DogBreed(rawValue: rawBreed) {
            self.selectedBreed = b
        } else {
            self.selectedBreed = .corgi
        }

        if let rawStyle = defaults.string(forKey: "spriteStyle"),
           let st = SpriteStyle(rawValue: rawStyle) {
            self.spriteStyle = st
        } else {
            self.spriteStyle = .hdVector
        }

        let savedScale = defaults.double(forKey: "pixelScale")
        self.pixelScale = savedScale > 1.0 ? CGFloat(savedScale) : 3.0

        let savedSpeed = defaults.double(forKey: "speedSetting")
        self.speedSetting = savedSpeed > 0.2 ? CGFloat(savedSpeed) : 1.0

        if defaults.object(forKey: "showSpeechBubbles") != nil {
            self.showSpeechBubbles = defaults.bool(forKey: "showSpeechBubbles")
        } else {
            self.showSpeechBubbles = true
        }

        if defaults.object(forKey: "soundEnabled") != nil {
            self.soundEnabled = defaults.bool(forKey: "soundEnabled")
        } else {
            self.soundEnabled = true
        }

        self.ghostClickThrough = defaults.bool(forKey: "ghostClickThrough")

        if let savedScenarios = defaults.stringArray(forKey: "enabledScenarios") {
            self.enabledScenarios = Set(savedScenarios.compactMap { ScenarioKind(rawValue: $0) })
        } else {
            self.enabledScenarios = Set(ScenarioKind.allCases)
        }

        SoundSynthesizer.shared.isEnabled = self.soundEnabled

        let geo = monitor.currentGeometry
        self.posX = (geo.patrolMinX + geo.patrolMaxX) * 0.5
        self.state = .patrol(targetX: geo.patrolMaxX - 40, pauseTimer: 0)
    }

    public func start() {
        monitor.onEvent = { [weak self] event in
            self?.handleSystemEvent(event)
        }
        monitor.onGeometryChanged = { [weak self] geo in
            guard let self else { return }
            self.posX = max(geo.stageMinX, min(geo.stageMaxX, self.posX))
        }
        monitor.start()

        let geo = monitor.currentGeometry
        posX = (geo.patrolMinX + geo.patrolMaxX) * 0.5
        say("Wuff! \(selectedBreed.petName) bewacht jetzt dein Dock! 🐾", duration: 4.0)
        logActivity(emoji: "🐾", "\(selectedBreed.petName) (\(selectedBreed.breedTitle)) ist aufs Dock gehüpft.")

        lastTickTimestamp = ProcessInfo.processInfo.systemUptime
        frameTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.stepFrame()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        frameTimer = timer
    }

    public func stop() {
        frameTimer?.invalidate()
        frameTimer = nil
        monitor.stop()
    }

    // MARK: - Hitbox in Screen Coordinates

    public var spritePointSize: CGSize {
        CGSize(
            width: CGFloat(DogPixelRenderer.canvasWidth) * pixelScale,
            height: CGFloat(DogPixelRenderer.canvasHeight) * pixelScale
        )
    }

    public var dogScreenHitRect: CGRect {
        let geo = monitor.currentGeometry
        let w = CGFloat(26) * pixelScale
        let h = CGFloat(22) * pixelScale
        return CGRect(
            x: posX - w * 0.5,
            y: geo.groundY + yAboveGround,
            width: w,
            height: h
        )
    }

    public var isBeingDragged: Bool {
        if case .dragged = state { return true }
        return false
    }

    // MARK: - User & Toy Actions

    public func throwToy(_ kind: ToyKind, nearX: CGFloat? = nil) {
        let geo = monitor.currentGeometry
        let spawnLeft = Bool.random()
        let startX = nearX ?? (spawnLeft ? geo.stageMinX + 60 : geo.stageMaxX - 60)
        let dir: CGFloat = (startX < geo.screenFrame.midX) ? 1.0 : -1.0
        let toy = PhysicsToy(
            kind: kind,
            x: startX,
            yAboveGround: CGFloat.random(in: 170...250),
            vx: dir * CGFloat.random(in: 210...340),
            vy: CGFloat.random(in: 60...150)
        )
        toys.append(toy)
        if toys.count > 5 { toys.removeFirst() }

        SoundSynthesizer.shared.playJumpBoing()
        state = .fetchingToy
        let label = kind == .tennisBall ? "Tennisball" : (kind == .bone ? "Knochen" : "Leckerli")
        say("\(label)!! Meins, meins!!", duration: 2.5)
        logActivity(emoji: kind == .tennisBall ? "🎾" : (kind == .bone ? "🦴" : "🥩"), "\(label) aufs Dock geworfen!")
    }

    public func rainTreats() {
        let geo = monitor.currentGeometry
        for i in 0..<3 {
            let frac = CGFloat(i + 1) / 4.0
            let x = geo.patrolMinX + (geo.patrolMaxX - geo.patrolMinX) * frac
            let toy = PhysicsToy(
                kind: .treat,
                x: x + CGFloat.random(in: -30...30),
                yAboveGround: CGFloat.random(in: 190...280),
                vx: CGFloat.random(in: -70...70),
                vy: CGFloat.random(in: 20...90)
            )
            toys.append(toy)
        }
        SoundSynthesizer.shared.playHappyChime()
        state = .fetchingToy
        say("LECKERLI-REGEN!! Bester Tag überhaupt!! 🥩", duration: 3.2)
        logActivity(emoji: "🥩", "Leckerli-Regen über dem Dock ausgelöst!")
    }

    public func triggerBackflip() {
        guard !isBeingDragged else { return }
        vy = 350 * selectedBreed.jumpMultiplier
        vx = (facingLeft ? -1 : 1) * 70
        state = .backflip(progress: 0)
        SoundSynthesizer.shared.playJumpBoing()
        spawnParticles(glyph: .star, count: 6, color: .systemYellow, yOffset: 24)
        say("Hopp!! Zirkus-Salto! ✨", duration: 2.4)
        logActivity(emoji: "🤸", "\(selectedBreed.petName) hat einen Rückwärtssalto gemacht!")
    }

    public func petDog() {
        guard !isBeingDragged else { return }
        state = .bellyRub(remaining: 3.2)
        SoundSynthesizer.shared.playHappyChime()
        spawnParticles(glyph: .heart, count: 6, color: .systemPink, yOffset: 30)
        say("Awww ja, genau da am Bauch kraulen! ♥", duration: 2.8)
    }

    public func handleMouseHoveredOnDog(screenPoint: CGPoint) {
        guard !isPaused, !isBeingDragged else { return }
        if let prev = lastHoverMousePoint {
            let dist = hypot(screenPoint.x - prev.x, screenPoint.y - prev.y)
            if dist > 1 && dist < 45 {
                petStrokeDistance += dist
                if petStrokeDistance >= 120 {
                    petStrokeDistance = 0
                    petDog()
                }
            }
        }
        lastHoverMousePoint = screenPoint
    }

    public func resetMouseHover() {
        lastHoverMousePoint = nil
        petStrokeDistance = max(0, petStrokeDistance - 25)
    }

    public func handleDogClicked() {
        guard !isPaused else { return }
        vy = max(vy, 210 * selectedBreed.jumpMultiplier)
        squashX = 0.85
        squashY = 1.18
        SoundSynthesizer.shared.playBark(baseFreq: selectedBreed.barkBaseFrequency, excited: true)
        spawnParticles(glyph: .heart, count: 4, color: .systemRed, yOffset: 34)
        let quotes = [
            "Wuff! Hallo Mensch! 🐾",
            "Hast du ein Leckerli für \(selectedBreed.petName)?",
            "*Schwanzwedel-Turbo aktiviert!*",
            "Öffne ein Fenster, ich schnapp es mir!"
        ]
        say(quotes.randomElement()!, duration: 2.5)
    }

    public func beginDraggingDog(screenPoint: CGPoint) {
        let geo = monitor.currentGeometry
        state = .dragged
        vx = 0
        vy = 0
        rotationRadians = 0
        posX = max(geo.stageMinX, min(geo.stageMaxX, screenPoint.x))
        yAboveGround = max(0, min(310, screenPoint.y - geo.groundY - 26))
        SoundSynthesizer.shared.playJumpBoing()
        say("Huch!! Ich fliege!! 🐾", duration: 2.0)
    }

    public func updateDraggingDog(screenPoint: CGPoint) {
        guard isBeingDragged else { return }
        let geo = monitor.currentGeometry
        let newX = max(geo.stageMinX, min(geo.stageMaxX, screenPoint.x))
        if abs(newX - posX) > 1.5 {
            facingLeft = newX < posX
        }
        posX = newX
        yAboveGround = max(0, min(320, screenPoint.y - geo.groundY - 26))
    }

    public func endDraggingDog() {
        guard isBeingDragged else { return }
        state = .fallingFromDrag
        vy = 0
    }

    // MARK: - Trigger Scenarios (Automatic & Manual Preview)

    public func previewScenario(_ scenario: ScenarioKind) {
        let geo = monitor.currentGeometry
        switch scenario {
        case .windowSnap:
            let demoX = max(geo.stageMinX + 120, min(geo.stageMaxX - 120, posX + (Bool.random() ? 180 : -180)))
            let snapH: CGFloat = 185
            demoWindowTarget = DemoWindowTarget(
                centerX: demoX,
                bottomYAboveGround: snapH,
                title: "Neues Fenster",
                remaining: 3.4
            )
            startWindowSnap(ownerName: "Demo-Fenster", targetX: demoX, windowBottomAboveGround: snapH, force: true)
        case .windowChase:
            let targetX = (posX < geo.screenFrame.midX) ? geo.patrolMaxX - 30 : geo.patrolMinX + 30
            triggerScenarioIfAllowed(.windowChase, force: true, contextLabel: "Safari") {
                self.state = .windowChase(owner: "Safari", targetX: targetX, remaining: 3.6)
                SoundSynthesizer.shared.playBark(baseFreq: self.selectedBreed.barkBaseFrequency, excited: true)
            }
        case .appLaunchGreet:
            triggerScenarioIfAllowed(.appLaunchGreet, force: true, contextLabel: "Rechner") {
                self.vy = 220 * self.selectedBreed.jumpMultiplier
                self.state = .timedAction(kind: .greetApp, remaining: 3.0, total: 3.0)
                SoundSynthesizer.shared.playBark(baseFreq: self.selectedBreed.barkBaseFrequency, excited: true)
                self.spawnParticles(glyph: .star, count: 6, color: .systemYellow, yOffset: 30)
            }
        case .appQuitHowl:
            triggerScenarioIfAllowed(.appQuitHowl, force: true, contextLabel: "Vorschau") {
                self.state = .timedAction(kind: .howl, remaining: 3.2, total: 3.2)
                SoundSynthesizer.shared.playHowl(baseFreq: self.selectedBreed.barkBaseFrequency * 0.88)
            }
        case .mailmanBark:
            triggerScenarioIfAllowed(.mailmanBark, force: true, contextLabel: "Mail") {
                self.vy = 130
                self.state = .timedAction(kind: .barkMailman, remaining: 3.4, total: 3.4)
                SoundSynthesizer.shared.playBark(baseFreq: self.selectedBreed.barkBaseFrequency * 0.85, excited: true)
            }
        case .coderMode:
            triggerScenarioIfAllowed(.coderMode, force: true, contextLabel: "Xcode") {
                self.accessory = .nerdGlasses
                self.accessoryTimer = 8.0
                self.state = .timedAction(kind: .coderInspect, remaining: 4.5, total: 4.5)
            }
        case .finderSniff:
            triggerScenarioIfAllowed(.finderSniff, force: true, contextLabel: "Finder") {
                self.state = .timedAction(kind: .finderDig, remaining: 4.0, total: 4.0)
            }
        case .musicGroove:
            triggerScenarioIfAllowed(.musicGroove, force: true, contextLabel: "Musik") {
                self.state = .timedAction(kind: .musicGroove, remaining: 5.0, total: 5.0)
                SoundSynthesizer.shared.playHappyChime()
            }
        case .clipboardFetch:
            triggerScenarioIfAllowed(.clipboardFetch, force: true, contextLabel: "⌘C") {
                self.heldItem = .clipboardScroll
                self.heldItemTimer = 6.5
                self.vy = 160
                let dest = (self.posX < geo.screenFrame.midX) ? geo.patrolMaxX - 50 : geo.patrolMinX + 50
                self.state = .carryingPrize(remaining: 4.5, targetX: dest)
                SoundSynthesizer.shared.playSnapChomp()
            }
        case .turboTyping:
            triggerScenarioIfAllowed(.turboTyping, force: true, contextLabel: "Tastatur") {
                self.state = .timedAction(kind: .turboType, remaining: 3.8, total: 3.8)
            }
        case .dizzyScroll:
            triggerScenarioIfAllowed(.dizzyScroll, force: true, contextLabel: "Trackpad") {
                self.state = .timedAction(kind: .dizzyRoll, remaining: 4.0, total: 4.0)
            }
        case .photobomb:
            triggerScenarioIfAllowed(.photobomb, force: true, contextLabel: "Screenshot") {
                self.accessory = .sunglasses
                self.accessoryTimer = 5.5
                self.vy = 150
                self.state = .timedAction(kind: .photobombPose, remaining: 4.0, total: 4.0)
                self.spawnParticles(glyph: .star, count: 7, color: .white, yOffset: 34)
                SoundSynthesizer.shared.playHappyChime()
            }
        case .spaceSlide:
            triggerScenarioIfAllowed(.spaceSlide, force: true, contextLabel: "Space") {
                let dir: CGFloat = (self.posX < geo.screenFrame.midX) ? 1 : -1
                self.facingLeft = dir < 0
                self.state = .timedAction(kind: .spaceSkid(vx: dir * 360), remaining: 1.5, total: 1.5)
            }
        case .powerZoomies:
            triggerScenarioIfAllowed(.powerZoomies, force: true, contextLabel: "MagSafe") {
                let firstTarget = (self.posX < geo.screenFrame.midX) ? geo.stageMaxX - 50 : geo.stageMinX + 50
                self.state = .zoomies(remaining: 5.2, nextWaypointX: firstTarget)
                SoundSynthesizer.shared.playBark(baseFreq: self.selectedBreed.barkBaseFrequency * 1.1, excited: true)
            }
        case .idleSleep:
            triggerScenarioIfAllowed(.idleSleep, force: true, contextLabel: "Pause") {
                let hour = Calendar.current.component(.hour, from: Date())
                if hour >= 22 || hour < 6 {
                    self.heldItem = .slipper
                    self.heldItemTimer = 8.0
                }
                self.state = .sleeping
            }
        }
    }

    // MARK: - System Event Handling

    private func handleSystemEvent(_ event: MacSystemEvent) {
        guard !isPaused, !isBeingDragged else { return }
        let geo = monitor.currentGeometry

        switch event {
        case .newWindowOpened(let ownerName, let appKitFrame):
            let targetX = max(geo.stageMinX + 40, min(geo.stageMaxX - 40, appKitFrame.midX))
            let bottomAboveGround = max(85, min(250, appKitFrame.minY - geo.groundY))
            startWindowSnap(ownerName: ownerName, targetX: targetX, windowBottomAboveGround: bottomAboveGround, force: false)

        case .windowShaken(let ownerName, let targetX):
            let clampedX = max(geo.stageMinX + 40, min(geo.stageMaxX - 40, targetX))
            triggerScenarioIfAllowed(.windowChase, force: false, contextLabel: ownerName) {
                self.state = .windowChase(owner: ownerName, targetX: clampedX, remaining: 3.2)
                SoundSynthesizer.shared.playBark(baseFreq: self.selectedBreed.barkBaseFrequency, excited: true)
            }

        case .appLaunched(let appName):
            triggerScenarioIfAllowed(.appLaunchGreet, force: false, contextLabel: appName) {
                self.vy = 210 * self.selectedBreed.jumpMultiplier
                self.state = .timedAction(kind: .greetApp, remaining: 2.8, total: 2.8)
                SoundSynthesizer.shared.playBark(baseFreq: self.selectedBreed.barkBaseFrequency, excited: true)
                self.spawnParticles(glyph: .star, count: 5, color: .systemYellow, yOffset: 28)
            }

        case .appTerminated(let appName):
            triggerScenarioIfAllowed(.appQuitHowl, force: false, contextLabel: appName) {
                self.state = .timedAction(kind: .howl, remaining: 3.0, total: 3.0)
                SoundSynthesizer.shared.playHowl(baseFreq: self.selectedBreed.barkBaseFrequency * 0.88)
            }

        case .appActivated(let appName, let bundleID):
            handleAppCategoryReaction(appName: appName, bundleID: bundleID)

        case .clipboardCopied:
            triggerScenarioIfAllowed(.clipboardFetch, force: false, contextLabel: "⌘C") {
                self.heldItem = .clipboardScroll
                self.heldItemTimer = 6.5
                self.vy = 145
                let dest = (self.posX < geo.screenFrame.midX) ? geo.patrolMaxX - 45 : geo.patrolMinX + 45
                self.state = .carryingPrize(remaining: 4.2, targetX: dest)
                SoundSynthesizer.shared.playSnapChomp()
            }

        case .turboTypingDetected:
            triggerScenarioIfAllowed(.turboTyping, force: false, contextLabel: "Tastatur") {
                self.state = .timedAction(kind: .turboType, remaining: 3.6, total: 3.6)
            }

        case .dizzyScrollDetected:
            triggerScenarioIfAllowed(.dizzyScroll, force: false, contextLabel: "Scroll") {
                self.state = .timedAction(kind: .dizzyRoll, remaining: 3.8, total: 3.8)
            }

        case .screenshotStarted:
            triggerScenarioIfAllowed(.photobomb, force: false, contextLabel: "Screenshot") {
                self.accessory = .sunglasses
                self.accessoryTimer = 5.5
                self.vy = 140
                self.state = .timedAction(kind: .photobombPose, remaining: 3.8, total: 3.8)
                self.spawnParticles(glyph: .star, count: 6, color: .white, yOffset: 32)
            }

        case .spaceChanged:
            triggerScenarioIfAllowed(.spaceSlide, force: false, contextLabel: "Space") {
                let dir: CGFloat = Bool.random() ? 1 : -1
                self.facingLeft = dir < 0
                self.state = .timedAction(kind: .spaceSkid(vx: dir * 340), remaining: 1.4, total: 1.4)
            }

        case .chargerConnected:
            triggerScenarioIfAllowed(.powerZoomies, force: false, contextLabel: "Strom") {
                self.showHungryBowl = false
                let firstTarget = (self.posX < geo.screenFrame.midX) ? geo.stageMaxX - 50 : geo.stageMinX + 50
                self.state = .zoomies(remaining: 5.0, nextWaypointX: firstTarget)
                SoundSynthesizer.shared.playBark(baseFreq: self.selectedBreed.barkBaseFrequency * 1.12, excited: true)
            }

        case .lowBattery(let pct):
            guard enabledScenarios.contains(.powerZoomies) else { return }
            showHungryBowl = true
            state = .timedAction(kind: .hungryWhine, remaining: 5.0, total: 5.0)
            say("Akku nur noch \(pct)%... mein Futternapf ist auch leer! 🥺", duration: 4.2)
            logActivity(emoji: "🥣", "\(selectedBreed.petName) jammert wegen \(pct)% Akku vor dem leeren Napf.")

        case .userBecameIdle:
            guard enabledScenarios.contains(.idleSleep) else { return }
            let hour = Calendar.current.component(.hour, from: Date())
            if hour >= 23 || hour < 5 {
                heldItem = .slipper
                heldItemTimer = 14.0
                say("Es ist spät, Mensch! Ich hab deine Pantoffeln geholt... Zzz", duration: 4.5)
            } else {
                say(ScenarioKind.idleSleep.randomSpeechLine(petName: selectedBreed.petName), duration: 3.5)
            }
            state = .sleeping
            logActivity(emoji: "😴", "\(selectedBreed.petName) hat sich zum Schlafen zusammengerollt.")

        case .userWokeUp:
            if case .sleeping = state {
                vy = 130
                state = .patrol(targetX: randomPatrolX(), pauseTimer: 0.4)
                say("Oh, du bist wieder da! *Streck & Wedel*", duration: 2.4)
            }
        }
    }

    private func handleAppCategoryReaction(appName: String, bundleID: String) {
        let lowerName = appName.lowercased()
        let lowerBundle = bundleID.lowercased()

        // Mail / Chat -> Briefträger-Alarm!
        let mailApps = ["mail", "slack", "teams", "discord", "messages", "nachrichten", "whatsapp", "telegram", "outlook", "thunderbird"]
        if mailApps.contains(where: { lowerName.contains($0) || lowerBundle.contains($0) }) {
            triggerScenarioIfAllowed(.mailmanBark, force: false, contextLabel: appName) {
                self.vy = 125
                self.state = .timedAction(kind: .barkMailman, remaining: 3.2, total: 3.2)
                SoundSynthesizer.shared.playBark(baseFreq: self.selectedBreed.barkBaseFrequency * 0.85, excited: true)
            }
            return
        }

        // Code / Terminal -> Nerdbrille & Bug-Schnüffler!
        let devApps = ["xcode", "code", "cursor", "terminal", "iterm", "warp", "ghostty", "intellij", "pycharm", "webstorm", "antigravity", "zed"]
        if devApps.contains(where: { lowerName.contains($0) || lowerBundle.contains($0) }) {
            triggerScenarioIfAllowed(.coderMode, force: false, contextLabel: appName) {
                self.accessory = .nerdGlasses
                self.accessoryTimer = 9.0
                self.state = .timedAction(kind: .coderInspect, remaining: 4.2, total: 4.2)
            }
            return
        }

        // Music / Audio -> Beat-Kopfnicker!
        let musicApps = ["music", "musik", "spotify", "podcasts", "tidal"]
        if musicApps.contains(where: { lowerName.contains($0) || lowerBundle.contains($0) }) {
            triggerScenarioIfAllowed(.musicGroove, force: false, contextLabel: appName) {
                self.state = .timedAction(kind: .musicGroove, remaining: 5.0, total: 5.0)
            }
            return
        }

        // Finder -> Datei-Ausbuddler!
        if lowerName == "finder" || lowerBundle == "com.apple.finder" {
            triggerScenarioIfAllowed(.finderSniff, force: false, contextLabel: "Finder") {
                self.state = .timedAction(kind: .finderDig, remaining: 3.8, total: 3.8)
            }
        }
    }

    private func startWindowSnap(
        ownerName: String,
        targetX: CGFloat,
        windowBottomAboveGround: CGFloat,
        force: Bool
    ) {
        triggerScenarioIfAllowed(.windowSnap, force: force, contextLabel: ownerName, announceImmediately: false) {
            self.say("Neues \(ownerName)-Fenster?! Warte!!", duration: 1.8)
            self.state = .windowSnapApproach(
                owner: ownerName,
                targetX: targetX,
                snapHeight: windowBottomAboveGround
            )
        }
    }

    private func triggerScenarioIfAllowed(
        _ kind: ScenarioKind,
        force: Bool,
        contextLabel: String?,
        announceImmediately: Bool = true,
        block: () -> Void
    ) {
        if !force {
            guard enabledScenarios.contains(kind) else { return }
            if let last = lastScenarioTriggerTime[kind],
               Date().timeIntervalSince(last) < kind.minimumCooldownSeconds {
                return
            }
            // Don't interrupt an active window-snap leap or toy fetch unless forced
            switch state {
            case .windowSnapApproach, .windowSnapCoil, .windowSnapLeap, .fetchingToy:
                if kind != .windowSnap { return }
            default:
                break
            }
        }

        lastScenarioTriggerTime[kind] = Date()
        block()
        if announceImmediately {
            let line = kind.randomSpeechLine(contextLabel: contextLabel, petName: selectedBreed.petName)
            say(line, duration: 3.3)
        }
        let targetNote = contextLabel.map { " (\($0))" } ?? ""
        logActivity(emoji: kind.emoji, "\(kind.title)\(targetNote)")
    }

    private func onBreedChanged() {
        spawnParticles(glyph: .smoke, count: 8, color: .white, yOffset: 18)
        vy = max(vy, 175)
        SoundSynthesizer.shared.playBark(baseFreq: selectedBreed.barkBaseFrequency, excited: true)
        say("Wuff! Hier ist \(selectedBreed.petName) (\(selectedBreed.breedTitle))!", duration: 3.2)
        logActivity(emoji: "🐕", "Hund gewechselt zu \(selectedBreed.petName) (\(selectedBreed.breedTitle)).")
    }

    // MARK: - 60 FPS Simulation Step

    private func stepFrame() {
        let now = ProcessInfo.processInfo.systemUptime
        let rawDt = now - lastTickTimestamp
        lastTickTimestamp = now
        let dt = min(0.05, max(0.004, rawDt))

        guard !isPaused else { return }

        animClock += dt
        particleEmitAccumulator += dt

        // Decay timers
        if var bubble = speechBubble {
            bubble.remaining -= dt
            speechBubble = bubble.remaining > 0 ? bubble : nil
        }
        if var demo = demoWindowTarget {
            demo.remaining -= dt
            demoWindowTarget = demo.remaining > 0 ? demo : nil
        }
        if heldItemTimer > 0 {
            heldItemTimer -= dt
            if heldItemTimer <= 0 { heldItem = .none }
        }
        if accessoryTimer > 0 {
            accessoryTimer -= dt
            if accessoryTimer <= 0 { accessory = .none }
        }

        // Smooth squash-and-stretch recovery
        squashX += (1.0 - squashX) * min(1.0, CGFloat(dt * 12.0))
        squashY += (1.0 - squashY) * min(1.0, CGFloat(dt * 12.0))

        updateToys(dt: dt)
        updateParticles(dt: dt)
        updateDogBehavior(dt: dt)

        onFrameUpdated?()
    }

    private func updateToys(dt: TimeInterval) {
        guard !toys.isEmpty else { return }
        let geo = monitor.currentGeometry
        let gravity: CGFloat = -920.0

        for i in toys.indices.reversed() {
            toys[i].age += dt
            if toys[i].age > 14.0 {
                toys.remove(at: i)
                continue
            }
            toys[i].vy += gravity * CGFloat(dt)
            toys[i].x += toys[i].vx * CGFloat(dt)
            toys[i].yAboveGround += toys[i].vy * CGFloat(dt)
            toys[i].rotation += toys[i].vx * CGFloat(dt) * 0.04

            // Screen side bounce
            if toys[i].x < geo.stageMinX {
                toys[i].x = geo.stageMinX
                toys[i].vx = abs(toys[i].vx) * 0.75
            } else if toys[i].x > geo.stageMaxX {
                toys[i].x = geo.stageMaxX
                toys[i].vx = -abs(toys[i].vx) * 0.75
            }

            // Dock floor bounce
            if toys[i].yAboveGround <= 0 {
                toys[i].yAboveGround = 0
                if abs(toys[i].vy) > 55 {
                    toys[i].vy = abs(toys[i].vy) * 0.62
                } else {
                    toys[i].vy = 0
                }
                toys[i].vx *= 0.90
            }
        }
    }

    private func updateParticles(dt: TimeInterval) {
        for i in particles.indices.reversed() {
            particles[i].life += dt
            if particles[i].life >= particles[i].maxLife {
                particles.remove(at: i)
                continue
            }
            particles[i].x += particles[i].vx * CGFloat(dt)
            particles[i].yAboveGround += particles[i].vy * CGFloat(dt)
            if particles[i].glyph == .dirt {
                particles[i].vy -= 420 * CGFloat(dt)
                if particles[i].yAboveGround < 0 { particles[i].yAboveGround = 0 }
            }
        }
    }

    private func updateDogBehavior(dt: TimeInterval) {
        let geo = monitor.currentGeometry
        let baseWalkSpeed = 76.0 * selectedBreed.speedMultiplier * speedSetting
        let walkFrame = Int(animClock * 8.0) % 4
        let runFrame = Int(animClock * 14.0) % 4
        let wagFrame = Int(animClock * 7.0) % 2

        // Apply vertical gravity whenever airborne (except while held by mouse)
        if !isBeingDragged && (yAboveGround > 0 || vy != 0) {
            let gravity: CGFloat = -980.0
            vy += gravity * CGFloat(dt)
            yAboveGround += vy * CGFloat(dt)
            if yAboveGround <= 0 {
                yAboveGround = 0
                if vy < -120 {
                    squashX = 1.18
                    squashY = 0.84
                }
                vy = 0
            }
        }

        switch state {
        case .dragged:
            currentPose = .dangling(swingFrame: Int(animClock * 6.0) % 2)
            currentExpression = .surprised
            rotationRadians = 0

        case .fallingFromDrag:
            currentPose = .leap(mouthOpen: false)
            currentExpression = .surprised
            if yAboveGround <= 0 {
                SoundSynthesizer.shared.playJumpBoing()
                say("Puh! Sanfte Landung auf dem Dock!", duration: 2.0)
                state = .patrol(targetX: randomPatrolX(), pauseTimer: 0.6)
            }

        case .backflip(let progress):
            let nextP = progress + dt
            let duration = 0.58
            let frac = min(1.0, nextP / duration)
            let dir: CGFloat = facingLeft ? 1.0 : -1.0
            rotationRadians = dir * CGFloat(frac * 2.0 * .pi)
            posX = clampStageX(posX + vx * CGFloat(dt))
            currentPose = .leap(mouthOpen: false)
            currentExpression = .happy
            if yAboveGround <= 0 && nextP > 0.18 {
                rotationRadians = 0
                state = .patrol(targetX: randomPatrolX(), pauseTimer: 0.8)
            } else {
                state = .backflip(progress: nextP)
            }

        case .windowSnapApproach(let owner, let targetX, let snapHeight):
            rotationRadians = 0
            let dx = targetX - posX
            if abs(dx) <= 16 {
                squashX = 1.14
                squashY = 0.86
                state = .windowSnapCoil(owner: owner, targetX: targetX, snapHeight: snapHeight, timer: 0.25)
            } else {
                let sprint = max(220, baseWalkSpeed * 2.9)
                facingLeft = dx < 0
                posX = clampStageX(posX + (dx > 0 ? 1 : -1) * sprint * CGFloat(dt))
                currentPose = .run(frame: runFrame)
                currentExpression = .fierceSnap
            }

        case .windowSnapCoil(let owner, let targetX, let snapHeight, let timer):
            let rem = timer - dt
            currentPose = .crouch(wagFrame: Int(animClock * 14.0) % 2)
            currentExpression = .fierceSnap
            if rem <= 0 {
                // Calculate jump impulse v = sqrt(2 * g * h) so the dog reaches the window edge!
                let targetJumpH = max(95, min(260, snapHeight * selectedBreed.jumpMultiplier))
                vy = sqrt(2.0 * 980.0 * targetJumpH)
                squashX = 0.82
                squashY = 1.22
                posX = targetX
                SoundSynthesizer.shared.playJumpBoing()
                state = .windowSnapLeap(owner: owner, snapHeight: targetJumpH, hasChomped: false)
            } else {
                state = .windowSnapCoil(owner: owner, targetX: targetX, snapHeight: snapHeight, timer: rem)
            }

        case .windowSnapLeap(let owner, let snapHeight, var hasChomped):
            if !hasChomped && (vy <= 45 || yAboveGround >= snapHeight * 0.86) {
                hasChomped = true
                squashX = 1.20
                squashY = 0.86
                SoundSynthesizer.shared.playSnapChomp()
                spawnParticles(glyph: .chompText, count: 1, color: .systemYellow, yOffset: 42)
                spawnParticles(glyph: .star, count: 8, color: .systemOrange, yOffset: 36)
                say(ScenarioKind.windowSnap.randomSpeechLine(contextLabel: owner, petName: selectedBreed.petName), duration: 3.2)
            }
            currentPose = .leap(mouthOpen: !hasChomped)
            currentExpression = .fierceSnap

            if yAboveGround <= 0 && hasChomped {
                state = .sitting(remaining: 1.3)
            } else {
                state = .windowSnapLeap(owner: owner, snapHeight: snapHeight, hasChomped: hasChomped)
            }

        case .windowChase(let owner, let targetX, let remaining):
            let rem = remaining - dt
            let dx = targetX - posX
            if abs(dx) > 12 {
                facingLeft = dx < 0
                posX = clampStageX(posX + (dx > 0 ? 1 : -1) * baseWalkSpeed * 2.5 * CGFloat(dt))
                currentPose = .run(frame: runFrame)
            } else {
                currentPose = .crouch(wagFrame: wagFrame)
            }
            currentExpression = .panting
            if rem <= 0 {
                state = .patrol(targetX: randomPatrolX(), pauseTimer: 0.6)
            } else {
                state = .windowChase(owner: owner, targetX: targetX, remaining: rem)
            }

        case .fetchingToy:
            guard let idx = nearestToyIndex() else {
                state = .patrol(targetX: randomPatrolX(), pauseTimer: 0.5)
                return
            }
            let targetToy = toys[idx]
            let dx = targetToy.x - posX
            facingLeft = dx < 0
            let chaseSpeed = max(210, baseWalkSpeed * 2.7)
            if abs(dx) > 10 {
                posX = clampStageX(posX + (dx > 0 ? 1 : -1) * chaseSpeed * CGFloat(dt))
            }
            // Jump to catch airborne ball/bone!
            if abs(dx) < 42 && targetToy.yAboveGround > 30 && targetToy.yAboveGround < 185 && yAboveGround == 0 {
                vy = min(460, sqrt(2.0 * 980.0 * (targetToy.yAboveGround + 20)))
                SoundSynthesizer.shared.playJumpBoing()
            }
            currentPose = yAboveGround > 4 ? .leap(mouthOpen: true) : .run(frame: runFrame)
            currentExpression = .panting

            // Catch check!
            if abs(targetToy.x - posX) < 28 && abs(targetToy.yAboveGround - yAboveGround) < 38 {
                let caught = toys.remove(at: idx)
                SoundSynthesizer.shared.playSnapChomp()
                switch caught.kind {
                case .tennisBall:
                    heldItem = .tennisBall
                    heldItemTimer = 6.0
                    say("HAB DEN BALL!! 🎾 Wirf nochmal!", duration: 2.8)
                case .bone:
                    heldItem = .bone
                    heldItemTimer = 7.0
                    say("Meins!! Bester Knochen überhaupt! 🦴", duration: 2.8)
                case .treat:
                    heldItem = .none
                    showHungryBowl = false
                    spawnParticles(glyph: .heart, count: 6, color: .systemPink, yOffset: 30)
                    say("*Mampf mampf!* Köstlich!! ♥", duration: 2.4)
                }
                if !toys.isEmpty {
                    state = .fetchingToy
                } else {
                    state = .carryingPrize(remaining: 3.2, targetX: (geo.patrolMinX + geo.patrolMaxX) * 0.5)
                }
            }

        case .carryingPrize(let remaining, let targetX):
            let rem = remaining - dt
            let dx = targetX - posX
            if abs(dx) > 12 {
                facingLeft = dx < 0
                posX = clampStageX(posX + (dx > 0 ? 1 : -1) * baseWalkSpeed * 1.25 * CGFloat(dt))
                currentPose = .walk(frame: walkFrame)
            } else {
                currentPose = .sit(wagFrame: wagFrame)
            }
            currentExpression = .happy
            if rem <= 0 {
                state = .patrol(targetX: randomPatrolX(), pauseTimer: 0.8)
            } else {
                state = .carryingPrize(remaining: rem, targetX: targetX)
            }

        case .zoomies(let remaining, var nextWaypointX):
            let rem = remaining - dt
            let dx = nextWaypointX - posX
            if abs(dx) < 22 {
                nextWaypointX = (posX < geo.screenFrame.midX)
                    ? CGFloat.random(in: (geo.screenFrame.midX + 120)...geo.stageMaxX)
                    : CGFloat.random(in: geo.stageMinX...(geo.screenFrame.midX - 120))
                vy = max(vy, 155)
            } else {
                facingLeft = dx < 0
                posX = clampStageX(posX + (dx > 0 ? 1 : -1) * max(320, baseWalkSpeed * 3.8) * CGFloat(dt))
            }
            currentPose = yAboveGround > 5 ? .leap(mouthOpen: false) : .run(frame: Int(animClock * 20.0) % 4)
            currentExpression = .panting

            if particleEmitAccumulator >= 0.09 {
                particleEmitAccumulator = 0
                spawnParticles(glyph: .spark, count: 1, color: .systemYellow, yOffset: 14)
            }

            if rem <= 0 {
                state = .sitting(remaining: 1.8)
                say("*Hechel hechel* Das tat gut!!", duration: 2.2)
            } else {
                state = .zoomies(remaining: rem, nextWaypointX: nextWaypointX)
            }

        case .sleeping:
            rotationRadians = 0
            currentPose = .sleep(breathFrame: Int(animClock * 1.2) % 2)
            currentExpression = .sleepy
            if particleEmitAccumulator >= 1.35 {
                particleEmitAccumulator = 0
                spawnParticles(glyph: .zzz, count: 1, color: .systemCyan, yOffset: 24)
            }

        case .bellyRub(let remaining):
            let rem = remaining - dt
            currentPose = .bellyRub(kickFrame: Int(animClock * 13.0) % 2)
            currentExpression = .happy
            if particleEmitAccumulator >= 0.45 {
                particleEmitAccumulator = 0
                spawnParticles(glyph: .heart, count: 1, color: .systemPink, yOffset: 26)
            }
            if rem <= 0 {
                state = .patrol(targetX: randomPatrolX(), pauseTimer: 0.6)
            } else {
                state = .bellyRub(remaining: rem)
            }

        case .timedAction(let kind, let remaining, let total):
            let rem = remaining - dt
            stepTimedAction(kind: kind, dt: dt, walkFrame: walkFrame, wagFrame: wagFrame)
            if rem <= 0 {
                rotationRadians = 0
                showHungryBowl = false
                state = .patrol(targetX: randomPatrolX(), pauseTimer: 0.7)
            } else {
                if case .spaceSkid(let curVx) = kind {
                    state = .timedAction(kind: .spaceSkid(vx: curVx * 0.94), remaining: rem, total: total)
                } else {
                    state = .timedAction(kind: kind, remaining: rem, total: total)
                }
            }

        case .sitting(let remaining):
            let rem = remaining - dt
            currentPose = .sit(wagFrame: wagFrame)
            currentExpression = .panting
            if rem <= 0 {
                state = .patrol(targetX: randomPatrolX(), pauseTimer: 0)
            } else {
                state = .sitting(remaining: rem)
            }

        case .patrol(var targetX, var pauseTimer):
            rotationRadians = 0
            if !toys.isEmpty {
                state = .fetchingToy
                return
            }
            if pauseTimer > 0 {
                pauseTimer -= dt
                currentPose = .sit(wagFrame: wagFrame)
                currentExpression = .happy
                state = .patrol(targetX: targetX, pauseTimer: pauseTimer)
                return
            }

            let dx = targetX - posX
            if abs(dx) < 10 {
                // Reached patrol point -> brief cute sit or choose new point along the Dock!
                let nextPause = Double.random(in: 1.2...3.4)
                targetX = randomPatrolX()
                state = .patrol(targetX: targetX, pauseTimer: nextPause)
            } else {
                facingLeft = dx < 0
                posX = clampStageX(posX + (dx > 0 ? 1 : -1) * baseWalkSpeed * CGFloat(dt))
                currentPose = .walk(frame: walkFrame)
                currentExpression = (Int(animClock) % 7 == 0) ? .panting : .happy
                state = .patrol(targetX: targetX, pauseTimer: 0)
            }
        }
    }

    private func stepTimedAction(kind: TimedActionKind, dt: TimeInterval, walkFrame: Int, wagFrame: Int) {
        switch kind {
        case .greetApp:
            currentPose = yAboveGround > 3 ? .leap(mouthOpen: false) : .sit(wagFrame: Int(animClock * 14.0) % 2)
            currentExpression = .panting
            if yAboveGround == 0 && Int(animClock * 10) % 7 == 0 {
                vy = 140 * selectedBreed.jumpMultiplier
            }
        case .howl:
            currentPose = .sit(wagFrame: 0)
            currentExpression = .howling
            if particleEmitAccumulator >= 0.65 {
                particleEmitAccumulator = 0
                spawnParticles(glyph: .musicNoteA, count: 1, color: .systemIndigo, yOffset: 36)
            }
        case .barkMailman:
            let barkOpen = Int(animClock * 9.0) % 2 == 0
            currentPose = barkOpen ? .crouch(wagFrame: wagFrame) : .walk(frame: 0)
            currentExpression = .angryBark
        case .coderInspect:
            let stepDir: CGFloat = facingLeft ? -1 : 1
            posX = clampPatrolX(posX + stepDir * 24.0 * CGFloat(dt))
            if posX <= monitor.currentGeometry.patrolMinX + 8 || posX >= monitor.currentGeometry.patrolMaxX - 8 {
                facingLeft.toggle()
            }
            currentPose = .sniffDig(frame: walkFrame)
            currentExpression = .happy
        case .finderDig:
            currentPose = .sniffDig(frame: Int(animClock * 12.0) % 4)
            currentExpression = .panting
            if particleEmitAccumulator >= 0.16 {
                particleEmitAccumulator = 0
                spawnParticles(glyph: .dirt, count: 2, color: .brown, yOffset: 6)
            }
        case .musicGroove:
            currentPose = .groove(frame: Int(animClock * 5.0) % 2)
            currentExpression = .happy
            if particleEmitAccumulator >= 0.42 {
                particleEmitAccumulator = 0
                let note: ParticleGlyph = Bool.random() ? .musicNoteA : .musicNoteB
                let colors: [NSColor] = [.systemPink, .systemCyan, .systemYellow, .systemGreen]
                spawnParticles(glyph: note, count: 1, color: colors.randomElement()!, yOffset: 34)
            }
        case .turboType:
            // Rapid front-paw tap dance!
            currentPose = .crouch(wagFrame: Int(animClock * 20.0) % 2)
            currentExpression = .surprised
            squashY = (Int(animClock * 22.0) % 2 == 0) ? 0.92 : 1.06
        case .dizzyRoll:
            currentPose = .dizzy(frame: Int(animClock * 10.0) % 2)
            currentExpression = .dizzy
            rotationRadians = sin(CGFloat(animClock * 9.0)) * 0.25
            if particleEmitAccumulator >= 0.35 {
                particleEmitAccumulator = 0
                spawnParticles(glyph: .star, count: 1, color: .systemYellow, yOffset: 34)
            }
        case .photobombPose:
            currentPose = .sit(wagFrame: wagFrame)
            currentExpression = .happy
        case .spaceSkid(let skidVx):
            posX = clampStageX(posX + skidVx * CGFloat(dt))
            currentPose = .skid
            currentExpression = .surprised
            if particleEmitAccumulator >= 0.12 {
                particleEmitAccumulator = 0
                spawnParticles(glyph: .smoke, count: 1, color: .lightGray, yOffset: 4)
            }
        case .hungryWhine:
            currentPose = .sit(wagFrame: 0)
            currentExpression = .surprised
        }
    }

    // MARK: - Helpers

    private func nearestToyIndex() -> Int? {
        guard !toys.isEmpty else { return nil }
        return toys.indices.min(by: { abs(toys[$0].x - posX) < abs(toys[$1].x - posX) })
    }

    private func randomPatrolX() -> CGFloat {
        let geo = monitor.currentGeometry
        return CGFloat.random(in: geo.patrolMinX...geo.patrolMaxX)
    }

    private func clampStageX(_ x: CGFloat) -> CGFloat {
        let geo = monitor.currentGeometry
        return max(geo.stageMinX, min(geo.stageMaxX, x))
    }

    private func clampPatrolX(_ x: CGFloat) -> CGFloat {
        let geo = monitor.currentGeometry
        return max(geo.patrolMinX, min(geo.patrolMaxX, x))
    }

    public func say(_ text: String, duration: TimeInterval = 3.0) {
        guard showSpeechBubbles else { return }
        speechBubble = SpeechBubbleState(text: text, remaining: duration, totalDuration: duration)
    }

    private func logActivity(emoji: String, _ message: String) {
        let entry = ActivityLogEntry(emoji: emoji, message: message)
        activityLog.insert(entry, at: 0)
        if activityLog.count > 25 {
            activityLog.removeLast(activityLog.count - 25)
        }
    }

    private func spawnParticles(glyph: ParticleGlyph, count: Int, color: NSColor, yOffset: CGFloat) {
        for _ in 0..<count {
            let p: StageParticle
            switch glyph {
            case .dirt:
                let backDir: CGFloat = facingLeft ? 1 : -1
                p = StageParticle(
                    x: posX + backDir * CGFloat.random(in: 8...18),
                    yAboveGround: yAboveGround + yOffset,
                    vx: backDir * CGFloat.random(in: 35...95),
                    vy: CGFloat.random(in: 90...165),
                    life: 0,
                    maxLife: 0.55,
                    glyph: .dirt,
                    color: color,
                    scale: CGFloat.random(in: 0.8...1.2)
                )
            case .chompText:
                p = StageParticle(
                    x: posX + (facingLeft ? -16 : 16),
                    yAboveGround: yAboveGround + yOffset,
                    vx: CGFloat.random(in: -15...15),
                    vy: 38,
                    life: 0,
                    maxLife: 0.95,
                    glyph: .chompText,
                    color: color,
                    scale: 1.0
                )
            default:
                p = StageParticle(
                    x: posX + CGFloat.random(in: -18...18),
                    yAboveGround: yAboveGround + yOffset + CGFloat.random(in: -6...8),
                    vx: CGFloat.random(in: -28...28),
                    vy: CGFloat.random(in: 28...68),
                    life: 0,
                    maxLife: Double.random(in: 0.85...1.45),
                    glyph: glyph,
                    color: color,
                    scale: CGFloat.random(in: 0.9...1.25)
                )
            }
            particles.append(p)
        }
        if particles.count > 45 {
            particles.removeFirst(particles.count - 45)
        }
    }
}
