import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private let simulation = DogSimulationController()
    private var stageWindow: OverlayStageWindow?
    private var controlWindow: NSWindow?
    private var statusItem: NSStatusItem?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments

        // Accessory mode keeps Cmd+Tab & Dock uncluttered while giving us Menu Bar + Windows!
        NSApp.setActivationPolicy(.accessory)

        setupStatusBarItem()
        setupOverlayStage()

        simulation.onOpenControlCenterRequested = { [weak self] in
            self?.openControlCenter()
        }
        simulation.start()

        // Open the Kennel & Scenario Control Center on launch unless --quiet is passed
        if !args.contains("--quiet") {
            openControlCenter()
        }
    }

    public func applicationWillTerminate(_ notification: Notification) {
        simulation.stop()
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openControlCenter()
        return true
    }

    // MARK: - Overlay Stage

    private func setupOverlayStage() {
        let stage = OverlayStageWindow(simulation: simulation)
        stage.showStage()
        self.stageWindow = stage
    }

    // MARK: - Control Center Window

    public func openControlCenter() {
        if controlWindow == nil {
            let hostingController = NSHostingController(rootView: KennelControlView(sim: simulation))
            let win = NSWindow(contentViewController: hostingController)
            win.title = "DockDog — Zwinger & Lustige Mac-Szenarien"
            win.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            win.setContentSize(NSSize(width: 820, height: 620))
            win.center()
            // Position slightly higher so the Dock at the bottom stays clearly visible while testing!
            if let screen = NSScreen.main {
                let wf = win.frame
                let y = min(screen.visibleFrame.maxY - wf.height - 24, screen.visibleFrame.minY + 140)
                win.setFrameOrigin(NSPoint(x: screen.visibleFrame.midX - wf.width * 0.5, y: max(screen.visibleFrame.minY + 60, y)))
            }
            win.isReleasedWhenClosed = false
            self.controlWindow = win
        }

        controlWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - Menu Bar Status Item

    private func setupStatusBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            if let img = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "DockDog") {
                img.isTemplate = true
                button.image = img
            } else {
                button.title = "🐾"
            }
            button.toolTip = "DockDog — Dein Hund auf dem Mac-Dock"
        }
        item.menu = buildStatusBarMenu()
        self.statusItem = item
    }

    private func buildStatusBarMenu() -> NSMenu {
        let menu = NSMenu(title: "DockDog")
        menu.delegate = self
        return menu
    }

    // MARK: - Icon Generator for .app Bundle (Pure CoreGraphics + ImageIO ICNS, Headless-Safe)

    public static func generateAppIconICNS(to outputICNSPath: String, previewSheetPath: String? = nil) {
        let sizes = [16, 32, 64, 128, 256, 512, 1024]
        let icnsURL = URL(fileURLWithPath: outputICNSPath) as CFURL
        if let dest = CGImageDestinationCreateWithURL(icnsURL, "com.apple.icns" as CFString, sizes.count, nil) {
            for px in sizes {
                if let cg = renderIconCGImage(size: px) {
                    let props: [CFString: Any] = [
                        kCGImagePropertyDPIWidth: 72,
                        kCGImagePropertyDPIHeight: 72
                    ]
                    CGImageDestinationAddImage(dest, cg, props as CFDictionary)
                }
            }
            CGImageDestinationFinalize(dest)
        }

        if let sheetPath = previewSheetPath {
            renderBreedPreviewSheet(to: sheetPath)
        }
    }

    private static func renderIconCGImage(size: Int) -> CGImage? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        let s = CGFloat(size) / 1024.0
        ctx.scaleBy(x: s, y: s)

        let inset: CGFloat = 68
        let squircle = CGRect(x: inset, y: inset, width: 1024 - inset * 2, height: 1024 - inset * 2)
        let path = CGPath(roundedRect: squircle, cornerWidth: 196, cornerHeight: 196, transform: nil)
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()

        let gradColors: [CGFloat] = [
            0.13, 0.21, 0.40, 1.0,
            0.24, 0.53, 0.88, 1.0
        ]
        if let grad = CGGradient(colorSpace: colorSpace, colorComponents: gradColors, locations: [0.0, 1.0], count: 2) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 512, y: inset), end: CGPoint(x: 512, y: 1024 - inset), options: [])
        }

        let dockRect = CGRect(x: 150, y: 150, width: 724, height: 120)
        let dockPath = CGPath(roundedRect: dockRect, cornerWidth: 38, cornerHeight: 38, transform: nil)
        ctx.setFillColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.28)
        ctx.addPath(dockPath)
        ctx.fillPath()
        ctx.setStrokeColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.52)
        ctx.setLineWidth(6)
        ctx.addPath(dockPath)
        ctx.strokePath()

        let key = DogSpriteKey(breed: .corgi, pose: .walk(frame: 1), expression: .panting)
        if let dogCG = DogHDVectorRenderer.shared.image(for: key) {
            ctx.interpolationQuality = .high
            ctx.draw(dogCG, in: CGRect(x: 165, y: 185, width: 710, height: 618))
        }
        ctx.restoreGState()
        return ctx.makeImage()
    }

    private static func renderBreedPreviewSheet(to path: String) {
        let cols = 4
        let rows = 3
        let w = 1200
        let h = 720
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return }

        ctx.setFillColor(red: 0.11, green: 0.14, blue: 0.20, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.interpolationQuality = .high

        for (i, breed) in DogBreed.allCases.prefix(cols * rows).enumerated() {
            let col = i % cols
            let row = (rows - 1) - (i / cols)
            let key = DogSpriteKey(breed: breed, pose: .walk(frame: 1), expression: .panting)
            if let cg = DogHDVectorRenderer.shared.image(for: key) {
                ctx.draw(cg, in: CGRect(x: 28 + col * 292, y: 20 + row * 232, width: 248, height: 214))
            }
        }

        if let out = ctx.makeImage(),
           let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, out, nil)
            CGImageDestinationFinalize(dest)
        }
    }
}

// MARK: - Dynamic Menu Bar Construction

extension AppDelegate: NSMenuDelegate {
    public func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let titleItem = NSMenuItem(
            title: "🐾 DockDog — \(simulation.selectedBreed.petName) (\(simulation.selectedBreed.breedTitle))",
            action: nil,
            keyEquivalent: ""
        )
        titleItem.isEnabled = false
        menu.addItem(titleItem)

        let openControls = NSMenuItem(title: "🏠 Zwinger & Szenarien öffnen…", action: #selector(menuOpenControls), keyEquivalent: ",")
        openControls.target = self
        menu.addItem(openControls)

        menu.addItem(.separator())

        // Breed selector submenu
        let breedMenu = NSMenu(title: "Hund auswählen")
        for breed in DogBreed.allCases {
            let bItem = NSMenuItem(title: "\(breed.petName) — \(breed.breedTitle)", action: #selector(menuSelectBreed(_:)), keyEquivalent: "")
            bItem.target = self
            bItem.representedObject = breed.rawValue
            bItem.state = (breed == simulation.selectedBreed) ? .on : .off
            breedMenu.addItem(bItem)
        }
        let breedRoot = NSMenuItem(title: "🐕 Hund auswählen", action: nil, keyEquivalent: "")
        breedRoot.submenu = breedMenu
        menu.addItem(breedRoot)

        // Quick Actions
        let ball = NSMenuItem(title: "🎾 Tennisball werfen", action: #selector(menuThrowBall), keyEquivalent: "")
        ball.target = self
        menu.addItem(ball)

        let bone = NSMenuItem(title: "🦴 Knochen werfen", action: #selector(menuThrowBone), keyEquivalent: "")
        bone.target = self
        menu.addItem(bone)

        let treats = NSMenuItem(title: "🥩 Leckerli-Regen", action: #selector(menuRainTreats), keyEquivalent: "")
        treats.target = self
        menu.addItem(treats)

        let snap = NSMenuItem(title: "🪟 Fenster-Schnapper testen", action: #selector(menuTestWindowSnap), keyEquivalent: "")
        snap.target = self
        menu.addItem(snap)

        let zoomies = NSMenuItem(title: "⚡ Zoomies auslösen", action: #selector(menuTestZoomies), keyEquivalent: "")
        zoomies.target = self
        menu.addItem(zoomies)

        menu.addItem(.separator())

        let ghostItem = NSMenuItem(title: "👻 Geister-Modus (Klicks durchlassen)", action: #selector(menuToggleGhost), keyEquivalent: "")
        ghostItem.target = self
        ghostItem.state = simulation.ghostClickThrough ? .on : .off
        menu.addItem(ghostItem)

        let soundItem = NSMenuItem(title: "🔊 Soundeffekte", action: #selector(menuToggleSound), keyEquivalent: "")
        soundItem.target = self
        soundItem.state = simulation.soundEnabled ? .on : .off
        menu.addItem(soundItem)

        let pauseItem = NSMenuItem(
            title: simulation.isPaused ? "▶️ Fortsetzen" : "⏸ Pausieren",
            action: #selector(menuTogglePause),
            keyEquivalent: ""
        )
        pauseItem.target = self
        menu.addItem(pauseItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "DockDog beenden", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func menuOpenControls() { openControlCenter() }
    @objc private func menuThrowBall() { simulation.throwToy(.tennisBall) }
    @objc private func menuThrowBone() { simulation.throwToy(.bone) }
    @objc private func menuRainTreats() { simulation.rainTreats() }
    @objc private func menuTestWindowSnap() { simulation.previewScenario(.windowSnap) }
    @objc private func menuTestZoomies() { simulation.previewScenario(.powerZoomies) }
    @objc private func menuToggleGhost() { simulation.ghostClickThrough.toggle() }
    @objc private func menuToggleSound() { simulation.soundEnabled.toggle() }
    @objc private func menuTogglePause() { simulation.isPaused.toggle() }
    @objc private func menuQuit() { NSApp.terminate(nil) }

    @objc private func menuSelectBreed(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let breed = DogBreed(rawValue: raw) {
            simulation.selectedBreed = breed
        }
    }
}
