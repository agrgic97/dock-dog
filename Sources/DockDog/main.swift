import AppKit
import Foundation

let args = CommandLine.arguments
if let idx = args.firstIndex(of: "--generate-icon"), idx + 1 < args.count {
    let sheetIdx = args.firstIndex(of: "--preview-sheet")
    let sheetPath = (sheetIdx != nil && sheetIdx! + 1 < args.count) ? args[sheetIdx! + 1] : nil
    MainActor.assumeIsolated {
        AppDelegate.generateAppIconICNS(to: args[idx + 1], previewSheetPath: sheetPath)
    }
    exit(0)
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.run()

