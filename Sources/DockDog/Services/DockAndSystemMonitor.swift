import AppKit
import CoreGraphics
import Foundation
import IOKit.ps

public struct DockSurfaceGeometry: Equatable, Sendable {
    public let screenFrame: CGRect
    public let groundY: CGFloat        // AppKit screen Y where the dog's paws stand
    public let patrolMinX: CGFloat     // Left bound of Dock stroll range
    public let patrolMaxX: CGFloat     // Right bound of Dock stroll range
    public let stageMinX: CGFloat      // Full reachable X range when chasing windows/balls
    public let stageMaxX: CGFloat
}

public enum MacSystemEvent: Sendable {
    case newWindowOpened(ownerName: String, appKitFrame: CGRect)
    case windowShaken(ownerName: String, targetX: CGFloat)
    case appLaunched(appName: String)
    case appTerminated(appName: String)
    case appActivated(appName: String, bundleID: String)
    case clipboardCopied
    case turboTypingDetected
    case dizzyScrollDetected
    case screenshotStarted
    case spaceChanged
    case chargerConnected
    case lowBattery(percent: Int)
    case userBecameIdle
    case userWokeUp
}

@MainActor
public final class DockAndSystemMonitor: NSObject {
    public var onEvent: ((MacSystemEvent) -> Void)?
    public var onGeometryChanged: ((DockSurfaceGeometry) -> Void)?

    public private(set) var currentGeometry: DockSurfaceGeometry

    private var pollTimer: Timer?
    private let ownPID: pid_t = ProcessInfo.processInfo.processIdentifier

    // Window tracking
    private var hasSeededWindows = false
    private var everSeenWindowIDs: Set<CGWindowID> = []
    private var previousWindowFrames: [CGWindowID: CGRect] = [:]
    private var windowShakeScore: [CGWindowID: Int] = [:]
    private var lastWindowDeltaSign: [CGWindowID: CGFloat] = [:]
    private var suppressNewWindowUntil: Date = .distantPast
    private var screenshotActive = false

    // Clipboard tracking
    private var lastPasteboardCount: Int = NSPasteboard.general.changeCount

    // Input rhythm & idle tracking
    private var fastTypingTicks: Int = 0
    private var fastScrollTicks: Int = 0
    private var isCurrentlyIdle: Bool = false

    // Power tracking
    private var wasOnACPower: Bool?
    private var reportedLowBatterySession = false

    private let ignoredWindowOwners: Set<String> = [
        "Dock",
        "Window Server",
        "WindowServer",
        "Control Center",
        "Kontrollzentrum",
        "Notification Center",
        "Mitteilungszentrale",
        "Spotlight",
        "SystemUIServer",
        "loginwindow",
        "Wallpaper",
        "TextInputMenuAgent",
        "TextInputSwitcher",
        "universalAccessAuthWarn"
    ]

    public override init() {
        let initialScreen = NSScreen.main ?? NSScreen.screens.first
        let frame = initialScreen?.frame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        self.currentGeometry = DockSurfaceGeometry(
            screenFrame: frame,
            groundY: (initialScreen?.visibleFrame.minY ?? 76) - 4,
            patrolMinX: frame.minX + frame.width * 0.20,
            patrolMaxX: frame.maxX - frame.width * 0.20,
            stageMinX: frame.minX + 48,
            stageMaxX: frame.maxX - 48
        )
        super.init()
    }

    public func start() {
        seedExistingWindows()
        refreshDockGeometry()
        wasOnACPower = readPowerState().isPluggedIn
        lastPasteboardCount = NSPasteboard.general.changeCount

        let wsCenter = NSWorkspace.shared.notificationCenter
        wsCenter.addObserver(
            self,
            selector: #selector(handleAppLaunched(_:)),
            name: NSWorkspace.didLaunchApplicationNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleAppTerminated(_:)),
            name: NSWorkspace.didTerminateApplicationNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleAppActivated(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleSpaceChanged(_:)),
            name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleScreensWake(_:)),
            name: NSWorkspace.screensDidWakeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleScreenParametersChanged(_:)),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        pollTimer?.invalidate()
        let timer = Timer(timeInterval: 0.35, target: self, selector: #selector(handlePollTimer(_:)), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    @objc private func handlePollTimer(_ timer: Timer) {
        tick()
    }

    public func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
    }

    private func seedExistingWindows() {
        let allList = CGWindowListCopyWindowInfo([.excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        for entry in allList {
            if let wid = entry[kCGWindowNumber as String] as? CGWindowID {
                everSeenWindowIDs.insert(wid)
            }
        }
        let onScreen = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        for entry in onScreen {
            if let wid = entry[kCGWindowNumber as String] as? CGWindowID,
               let rect = appKitRect(from: entry) {
                previousWindowFrames[wid] = rect
            }
        }
        hasSeededWindows = true
    }

    private func tick() {
        refreshDockGeometry()
        pollClipboard()
        pollInputRhythmAndIdle()
        pollWindows()
        pollPower()
    }

    public func refreshDockGeometry() {
        guard let screen = NSScreen.screens.first ?? NSScreen.main else { return }
        let frame = screen.frame
        let visible = screen.visibleFrame
        let bottomInset = visible.minY - frame.minY

        // Default patrol width on bottom Dock
        var groundY: CGFloat
        var patrolMinX = frame.minX + max(90, frame.width * 0.20)
        var patrolMaxX = frame.maxX - max(90, frame.width * 0.20)

        if bottomInset >= 22 {
            // Bottom Dock is visible! Paws stand cleanly right on the top edge of the Dock shelf.
            groundY = visible.minY - 5
        } else {
            // Dock is auto-hidden or placed on left/right side -> walk along bottom edge!
            groundY = frame.minY + 8
        }

        // Refine horizontal Dock pill bounds if macOS reports a narrower Dock window at the bottom
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        for entry in list {
            guard (entry[kCGWindowOwnerName as String] as? String) == "Dock",
                  let rect = appKitRect(from: entry) else { continue }
            // Look for horizontal bottom Dock bar window (not full-screen wallpaper window)
            if rect.height >= 36 && rect.height <= 160 &&
               rect.minY <= frame.minY + 40 &&
               rect.width >= 220 && rect.width <= frame.width * 0.94 {
                patrolMinX = max(frame.minX + 52, rect.minX + 24)
                patrolMaxX = min(frame.maxX - 52, rect.maxX - 24)
                if bottomInset < 22 {
                    groundY = max(groundY, rect.maxY - 5)
                }
                break
            }
        }

        if patrolMaxX - patrolMinX < 220 {
            patrolMinX = frame.midX - 160
            patrolMaxX = frame.midX + 160
        }

        let updated = DockSurfaceGeometry(
            screenFrame: frame,
            groundY: groundY,
            patrolMinX: patrolMinX,
            patrolMaxX: patrolMaxX,
            stageMinX: frame.minX + 46,
            stageMaxX: frame.maxX - 46
        )

        if updated != currentGeometry {
            currentGeometry = updated
            onGeometryChanged?(updated)
        }
    }

    private func pollClipboard() {
        let count = NSPasteboard.general.changeCount
        if count != lastPasteboardCount {
            lastPasteboardCount = count
            onEvent?(.clipboardCopied)
        }
    }

    private func pollInputRhythmAndIdle() {
        let secKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        let secScroll = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .scrollWheel)
        let secMouse = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .mouseMoved)
        let secClick = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .leftMouseDown)

        // Fast typing detection (sustained ~3.5 seconds of rapid keystrokes)
        if secKey < 0.22 {
            fastTypingTicks += 1
            if fastTypingTicks == 10 {
                onEvent?(.turboTypingDetected)
            }
        } else {
            fastTypingTicks = max(0, fastTypingTicks - 2)
        }

        // Fast doomscrolling detection (sustained ~3 seconds of rapid scrolling)
        if secScroll < 0.18 {
            fastScrollTicks += 1
            if fastScrollTicks == 9 {
                onEvent?(.dizzyScrollDetected)
            }
        } else {
            fastScrollTicks = max(0, fastScrollTicks - 2)
        }

        let minIdle = min(min(secKey, secScroll), min(secMouse, secClick))
        if minIdle >= 45.0 {
            if !isCurrentlyIdle {
                isCurrentlyIdle = true
                onEvent?(.userBecameIdle)
            }
        } else if isCurrentlyIdle && minIdle < 1.2 {
            isCurrentlyIdle = false
            onEvent?(.userWokeUp)
        }
    }

    private func pollWindows() {
        guard hasSeededWindows else { return }

        let onScreen = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []

        var newlyOpenedCandidates: [(String, CGRect)] = []
        var currentFrames: [CGWindowID: CGRect] = [:]
        var sawScreenshot = false

        for entry in onScreen {
            guard let wid = entry[kCGWindowNumber as String] as? CGWindowID else { continue }
            let owner = (entry[kCGWindowOwnerName as String] as? String) ?? ""
            let pid = (entry[kCGWindowOwnerPID as String] as? pid_t) ?? 0
            let layer = (entry[kCGWindowLayer as String] as? Int) ?? 0
            let alpha = (entry[kCGWindowAlpha as String] as? Double) ?? 1.0

            if pid == ownPID { continue }

            let lowerOwner = owner.lowercased()
            if lowerOwner.contains("screencapture") || lowerOwner == "screenshot" || lowerOwner == "bildschirmfoto" {
                sawScreenshot = true
            }

            if ignoredWindowOwners.contains(owner) {
                everSeenWindowIDs.insert(wid)
                continue
            }

            guard layer == 0, alpha > 0.15, let rect = appKitRect(from: entry) else {
                everSeenWindowIDs.insert(wid)
                continue
            }

            // Standard application window size filter
            let screen = currentGeometry.screenFrame
            let isReasonableWindow = rect.width >= 200 && rect.height >= 130 &&
                !(rect.width >= screen.width * 0.99 && rect.height >= screen.height * 0.99)

            currentFrames[wid] = rect

            if !everSeenWindowIDs.contains(wid) {
                everSeenWindowIDs.insert(wid)
                if isReasonableWindow && Date() >= suppressNewWindowUntil {
                    newlyOpenedCandidates.append((owner, rect))
                }
            } else if isReasonableWindow, let prev = previousWindowFrames[wid] {
                // Detect rapid horizontal window shaking / dragging!
                let dx = rect.midX - prev.midX
                let dy = abs(rect.midY - prev.midY)
                if abs(dx) >= 55 && abs(rect.width - prev.width) < 8 && dy < 160 {
                    let sign: CGFloat = dx > 0 ? 1 : -1
                    let prevSign = lastWindowDeltaSign[wid] ?? sign
                    lastWindowDeltaSign[wid] = sign
                    let bonus = (sign != prevSign) ? 2 : 1
                    let newScore = (windowShakeScore[wid] ?? 0) + bonus
                    windowShakeScore[wid] = newScore
                    if newScore >= 4 {
                        windowShakeScore[wid] = 0
                        onEvent?(.windowShaken(ownerName: owner, targetX: rect.midX))
                    }
                } else {
                    if let s = windowShakeScore[wid], s > 0 {
                        windowShakeScore[wid] = s - 1
                    }
                }
            }
        }

        previousWindowFrames = currentFrames

        if sawScreenshot && !screenshotActive {
            screenshotActive = true
            onEvent?(.screenshotStarted)
        } else if !sawScreenshot {
            screenshotActive = false
        }

        // Trigger window-snap when 1 or 2 genuinely new windows appear
        if !newlyOpenedCandidates.isEmpty && newlyOpenedCandidates.count <= 2,
           let target = newlyOpenedCandidates.first {
            onEvent?(.newWindowOpened(ownerName: target.0, appKitFrame: target.1))
        }

        // Prevent unbounded Set growth over days of uptime
        if everSeenWindowIDs.count > 1200 {
            let allExisting = CGWindowListCopyWindowInfo([.excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
            everSeenWindowIDs = Set(allExisting.compactMap { $0[kCGWindowNumber as String] as? CGWindowID })
        }
    }

    private func pollPower() {
        let state = readPowerState()
        if let prev = wasOnACPower, !prev && state.isPluggedIn {
            onEvent?(.chargerConnected)
        }
        wasOnACPower = state.isPluggedIn

        if let pct = state.batteryPercent {
            if !state.isPluggedIn && pct <= 20 && !reportedLowBatterySession {
                reportedLowBatterySession = true
                onEvent?(.lowBattery(percent: pct))
            } else if pct >= 30 || state.isPluggedIn {
                reportedLowBatterySession = false
            }
        }
    }

    private func readPowerState() -> (isPluggedIn: Bool, batteryPercent: Int?) {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              !sources.isEmpty else {
            return (true, nil)
        }
        for ps in sources {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, ps)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            let powerSource = (desc[kIOPSPowerSourceStateKey as String] as? String) ?? ""
            let isAC = (powerSource == kIOPSACPowerValue as String)
            let cur = desc[kIOPSCurrentCapacityKey as String] as? Int
            let maxCap = desc[kIOPSMaxCapacityKey as String] as? Int
            var pct: Int?
            if let c = cur, let m = maxCap, m > 0 {
                pct = Int((Double(c) / Double(m)) * 100.0)
            }
            return (isAC, pct)
        }
        return (true, nil)
    }

    private func appKitRect(from entry: [String: Any]) -> CGRect? {
        guard let boundsDict = entry[kCGWindowBounds as String] as? NSDictionary else { return nil }
        var cgRect = CGRect.zero
        guard CGRectMakeWithDictionaryRepresentation(boundsDict, &cgRect) else { return nil }
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 900
        let appKitY = primaryHeight - (cgRect.origin.y + cgRect.size.height)
        return CGRect(x: cgRect.origin.x, y: appKitY, width: cgRect.size.width, height: cgRect.size.height)
    }

    // MARK: - NSWorkspace Notifications

    @objc private func handleAppLaunched(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.processIdentifier != ownPID,
              let name = app.localizedName, !name.isEmpty else { return }
        // Suppress brief duplicate new-window trigger right on app launch if desired? Actually snapping at a newly opened window OR greeting the app are both fun, let's let appLaunched fire!
        onEvent?(.appLaunched(appName: name))
    }

    @objc private func handleAppTerminated(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.processIdentifier != ownPID,
              let name = app.localizedName, !name.isEmpty else { return }
        onEvent?(.appTerminated(appName: name))
    }

    @objc private func handleAppActivated(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.processIdentifier != ownPID else { return }
        let name = app.localizedName ?? ""
        let bundle = app.bundleIdentifier ?? ""
        onEvent?(.appActivated(appName: name, bundleID: bundle))
    }

    @objc private func handleSpaceChanged(_ note: Notification) {
        suppressNewWindowUntil = Date().addingTimeInterval(1.4)
        seedExistingWindows()
        onEvent?(.spaceChanged)
    }

    @objc private func handleScreensWake(_ note: Notification) {
        suppressNewWindowUntil = Date().addingTimeInterval(2.0)
        onEvent?(.chargerConnected) // Happy welcome-back zoomies!
    }

    @objc private func handleScreenParametersChanged(_ note: Notification) {
        refreshDockGeometry()
    }
}
