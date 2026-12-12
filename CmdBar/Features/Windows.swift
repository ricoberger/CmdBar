import AppKit
import ApplicationServices
import Foundation

enum WindowLayoutAction: String, CaseIterable, Identifiable, Sendable {
    // Halves
    case leftHalf
    case rightHalf
    case topHalf
    case bottomHalf

    // Horizontal thirds
    case leftThird
    case centerThird
    case rightThird
    case leftTwoThirds
    case rightTwoThirds

    // Vertical thirds
    case topThird
    case middleThird
    case bottomThird
    case topTwoThirds
    case bottomTwoThirds

    // Maximize & Center
    case maximize
    case center

    var id: String { rawValue }

    var title: String {
        switch self {
        case .leftHalf: return "Window: Left Half"
        case .rightHalf: return "Window: Right Half"
        case .topHalf: return "Window: Top Half"
        case .bottomHalf: return "Window: Bottom Half"
        case .leftThird: return "Window: Left Third"
        case .centerThird: return "Window: Center Third"
        case .rightThird: return "Window: Right Third"
        case .leftTwoThirds: return "Window: Left Two Thirds"
        case .rightTwoThirds: return "Window: Right Two Thirds"
        case .topThird: return "Window: Top Third"
        case .middleThird: return "Window: Middle Third"
        case .bottomThird: return "Window: Bottom Third"
        case .topTwoThirds: return "Window: Top Two Thirds"
        case .bottomTwoThirds: return "Window: Bottom Two Thirds"
        case .maximize: return "Window: Maximize"
        case .center: return "Window: Center"
        }
    }

    var subtitle: String {
        switch self {
        case .leftHalf: return "Snap active window to left 1/2"
        case .rightHalf: return "Snap active window to right 1/2"
        case .topHalf: return "Snap active window to top 1/2"
        case .bottomHalf: return "Snap active window to bottom 1/2"
        case .leftThird: return "Snap active window to left 1/3"
        case .centerThird: return "Snap active window to center 1/3"
        case .rightThird: return "Snap active window to right 1/3"
        case .leftTwoThirds: return "Snap active window to left 2/3"
        case .rightTwoThirds: return "Snap active window to right 2/3"
        case .topThird: return "Snap active window to top 1/3"
        case .middleThird: return "Snap active window to middle 1/3"
        case .bottomThird: return "Snap active window to bottom 1/3"
        case .topTwoThirds: return "Snap active window to top 2/3"
        case .bottomTwoThirds: return "Snap active window to bottom 2/3"
        case .maximize: return "Fill visible screen area"
        case .center: return "Center active window on screen"
        }
    }

    var symbolName: String {
        switch self {
        case .leftHalf: return "rectangle.lefthalf.inset.filled"
        case .rightHalf: return "rectangle.righthalf.inset.filled"
        case .topHalf: return "rectangle.tophalf.inset.filled"
        case .bottomHalf: return "rectangle.bottomhalf.inset.filled"
        case .leftThird, .leftTwoThirds: return "rectangle.leadingthird.inset.filled"
        case .centerThird, .middleThird: return "rectangle.center.inset.filled"
        case .rightThird, .rightTwoThirds: return "rectangle.trailingthird.inset.filled"
        case .topThird, .topTwoThirds: return "rectangle.topthird.inset.filled"
        case .bottomThird, .bottomTwoThirds: return "rectangle.bottomthird.inset.filled"
        case .maximize: return "rectangle.inset.filled"
        case .center: return "viewfinder"
        }
    }

    var keywords: [String] {
        switch self {
        case .leftHalf: return ["left", "half", "1/2", "50", "tile", "snap", "window"]
        case .rightHalf: return ["right", "half", "1/2", "50", "tile", "snap", "window"]
        case .topHalf: return ["top", "half", "1/2", "50", "tile", "snap", "window"]
        case .bottomHalf: return ["bottom", "half", "1/2", "50", "tile", "snap", "window"]
        case .leftThird: return ["left", "third", "1/3", "tile", "snap", "window"]
        case .centerThird: return ["center", "middle", "third", "1/3", "tile", "snap", "window"]
        case .rightThird: return ["right", "third", "1/3", "tile", "snap", "window"]
        case .leftTwoThirds: return ["left", "two thirds", "2/3", "tile", "snap", "window"]
        case .rightTwoThirds: return ["right", "two thirds", "2/3", "tile", "snap", "window"]
        case .topThird: return ["top", "third", "1/3", "tile", "snap", "window"]
        case .middleThird: return ["middle", "third", "1/3", "vertical", "tile", "snap", "window"]
        case .bottomThird: return ["bottom", "third", "1/3", "tile", "snap", "window"]
        case .topTwoThirds: return ["top", "two thirds", "2/3", "tile", "snap", "window"]
        case .bottomTwoThirds: return ["bottom", "two thirds", "2/3", "tile", "snap", "window"]
        case .maximize: return ["max", "maximize", "full", "fill", "window"]
        case .center: return ["center", "middle", "window"]
        }
    }
}

struct OpenWindowItem: Identifiable {
    let id: String
    let title: String
    let appName: String
    let pid: pid_t
    let windowIndex: Int
    let appIcon: NSImage?
    let axWindow: AXUIElement?
}

struct Windows {
    static func isAccessibilityTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    static func requestAccessibilityPermission() {
        let promptKey = "AXTrustedCheckOptionPrompt" as CFString
        let options = [promptKey: kCFBooleanTrue!] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Pure geometry calculation in Quartz/AX top-left coordinates within a visible screen rect.
    nonisolated static func targetFrame(
        for action: WindowLayoutAction,
        in visibleRect: CGRect,
        centerWidthPercent: Int = 75,
        centerHeightPercent: Int = 75
    ) -> CGRect {
        let x = visibleRect.origin.x
        let y = visibleRect.origin.y
        let w = visibleRect.width
        let h = visibleRect.height

        switch action {
        case .leftHalf:
            return CGRect(x: x, y: y, width: floor(w / 2), height: h)
        case .rightHalf:
            let halfW = floor(w / 2)
            return CGRect(x: x + halfW, y: y, width: w - halfW, height: h)
        case .topHalf:
            return CGRect(x: x, y: y, width: w, height: floor(h / 2))
        case .bottomHalf:
            let halfH = floor(h / 2)
            return CGRect(x: x, y: y + halfH, width: w, height: h - halfH)

        case .leftThird:
            return CGRect(x: x, y: y, width: floor(w / 3), height: h)
        case .centerThird:
            let thirdW = floor(w / 3)
            return CGRect(x: x + thirdW, y: y, width: thirdW, height: h)
        case .rightThird:
            let twoThirdsW = floor(w * 2 / 3)
            return CGRect(x: x + twoThirdsW, y: y, width: w - twoThirdsW, height: h)
        case .leftTwoThirds:
            return CGRect(x: x, y: y, width: floor(w * 2 / 3), height: h)
        case .rightTwoThirds:
            let thirdW = floor(w / 3)
            return CGRect(x: x + thirdW, y: y, width: w - thirdW, height: h)

        case .topThird:
            return CGRect(x: x, y: y, width: w, height: floor(h / 3))
        case .middleThird:
            let thirdH = floor(h / 3)
            return CGRect(x: x, y: y + thirdH, width: w, height: thirdH)
        case .bottomThird:
            let twoThirdsH = floor(h * 2 / 3)
            return CGRect(x: x, y: y + twoThirdsH, width: w, height: h - twoThirdsH)
        case .topTwoThirds:
            return CGRect(x: x, y: y, width: w, height: floor(h * 2 / 3))
        case .bottomTwoThirds:
            let thirdH = floor(h / 3)
            return CGRect(x: x, y: y + thirdH, width: w, height: h - thirdH)

        case .maximize:
            return visibleRect

        case .center:
            let clampedW = CGFloat(min(max(centerWidthPercent, 30), 95)) / 100.0
            let clampedH = CGFloat(min(max(centerHeightPercent, 30), 95)) / 100.0
            let targetW = floor(w * clampedW)
            let targetH = floor(h * clampedH)
            let centeredX = x + floor((w - targetW) / 2)
            let centeredY = y + floor((h - targetH) / 2)
            return CGRect(x: centeredX, y: centeredY, width: targetW, height: targetH)
        }
    }

    /// Converts a Cocoa NSScreen visibleFrame (bottom-left origin) into Quartz/AX top-left coordinates.
    nonisolated static func cocoaToQuartzRect(_ cocoaRect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(
            x: cocoaRect.origin.x,
            y: primaryScreenHeight - cocoaRect.origin.y - cocoaRect.height,
            width: cocoaRect.width,
            height: cocoaRect.height
        )
    }

    /// Applies a layout action to the focused window of `targetApp`.
    @discardableResult
    static func applyLayout(
        _ action: WindowLayoutAction,
        to targetApp: NSRunningApplication?,
        centerWidthPercent: Int = 75,
        centerHeightPercent: Int = 75
    ) -> Bool {
        guard isAccessibilityTrusted() else {
            requestAccessibilityPermission()
            return false
        }

        let app = targetApp ?? NSWorkspace.shared.frontmostApplication
        guard let pid = app?.processIdentifier else { return false }

        let axApp = AXUIElementCreateApplication(pid)
        guard let window = focusedWindow(of: axApp) else { return false }

        let currentFrame = axFrame(of: window)
        let screen = screenContaining(axFrame: currentFrame) ?? NSScreen.main ?? NSScreen.screens.first
        guard let screen else { return false }

        let primaryHeight = primaryScreenHeight()
        let visibleQuartz = cocoaToQuartzRect(screen.visibleFrame, primaryScreenHeight: primaryHeight)
        let target = targetFrame(
            for: action,
            in: visibleQuartz,
            centerWidthPercent: centerWidthPercent,
            centerHeightPercent: centerHeightPercent
        )

        // Move -> Resize -> Move helps prevent macOS clamping windows near display edges
        setAXPosition(target.origin, on: window)
        setAXSize(target.size, on: window)
        setAXPosition(target.origin, on: window)

        app?.activate(options: [])
        return true
    }

    /// Lists currently open standard windows across running apps (including windows on other Spaces).
    static func listOpenWindows() -> [OpenWindowItem] {
        let myPID = ProcessInfo.processInfo.processIdentifier
        let runningApps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier != myPID && !$0.isTerminated
        }

        var items: [OpenWindowItem] = []
        var seenPIDs: Set<pid_t> = []
        var seenKeys: Set<String> = []

        // 1. Collect AX windows on the current Space (gives exact per-window AXUIElement handles)
        if isAccessibilityTrusted() {
            for app in runningApps {
                let axApp = AXUIElementCreateApplication(app.processIdentifier)
                var value: CFTypeRef?
                guard AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &value) == .success,
                      let windows = value as? [AXUIElement]
                else { continue }

                let appName = app.localizedName ?? "App"
                let icon = app.icon

                for (idx, win) in windows.enumerated() {
                    // Require an actual AXWindow with standard window subrole
                    // (skips Finder's AXScrollArea Desktop element and floating sheets/popovers)
                    var roleRef: CFTypeRef?
                    guard AXUIElementCopyAttributeValue(win, kAXRoleAttribute as CFString, &roleRef) == .success,
                          (roleRef as? String) == (kAXWindowRole as String)
                    else { continue }

                    var subroleRef: CFTypeRef?
                    if AXUIElementCopyAttributeValue(win, kAXSubroleAttribute as CFString, &subroleRef) == .success,
                       let subrole = subroleRef as? String,
                       subrole != kAXStandardWindowSubrole as String {
                        continue
                    }

                    var titleRef: CFTypeRef?
                    _ = AXUIElementCopyAttributeValue(win, kAXTitleAttribute as CFString, &titleRef)
                    let rawTitle = (titleRef as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    let title = rawTitle.isEmpty ? appName : rawTitle

                    seenPIDs.insert(app.processIdentifier)
                    seenKeys.insert("\(app.processIdentifier)|\(title)")
                    items.append(
                        OpenWindowItem(
                            id: "win-\(app.processIdentifier)-\(idx)-\(title)",
                            title: title,
                            appName: appName,
                            pid: app.processIdentifier,
                            windowIndex: idx,
                            appIcon: icon,
                            axWindow: win
                        )
                    )
                }
            }
        }

        // 2. Supplement with windows on other Spaces (and fallback when Accessibility isn't granted)
        let cgItems = listWindowsViaCGWindowList(
            runningApps: runningApps,
            existingPIDs: seenPIDs,
            existingKeys: seenKeys
        )
        items.append(contentsOf: cgItems)
        return items
    }

    static func focusWindow(_ item: OpenWindowItem) {
        if let axWindow = item.axWindow {
            AXUIElementSetAttributeValue(axWindow, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
            AXUIElementSetAttributeValue(axWindow, kAXMainAttribute as CFString, kCFBooleanTrue)
            AXUIElementPerformAction(axWindow, kAXRaiseAction as CFString)
        }
        if let app = NSRunningApplication(processIdentifier: item.pid) {
            app.activate(options: [])
        }
    }

    // MARK: - Private AX Helpers

    private static func listWindowsViaCGWindowList(
        runningApps: [NSRunningApplication],
        existingPIDs: Set<pid_t>,
        existingKeys: Set<String>
    ) -> [OpenWindowItem] {
        let appByPID = Dictionary(uniqueKeysWithValues: runningApps.map { ($0.processIdentifier, $0) })
        let options: CGWindowListOption = [.optionAll, .excludeDesktopElements]
        guard let infoList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        var items: [OpenWindowItem] = []
        var seenPIDs = existingPIDs
        var seenKeys = existingKeys
        var fallbackPIDs: [pid_t] = []
        var fallbackPIDSet: Set<pid_t> = []

        for (idx, info) in infoList.enumerated() {
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  let app = appByPID[pid],
                  let layer = info[kCGWindowLayer as String] as? Int,
                  layer == 0,
                  let bounds = info[kCGWindowBounds as String] as? [String: CGFloat]
            else { continue }

            let width = bounds["Width"] ?? 0
            let height = bounds["Height"] ?? 0
            guard width >= 100, height >= 100 else { continue }

            let rawTitle = (info[kCGWindowName as String] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let appName = app.localizedName ?? "App"

            if !rawTitle.isEmpty {
                let key = "\(pid)|\(rawTitle)"
                guard !seenKeys.contains(key) else { continue }
                seenKeys.insert(key)
                seenPIDs.insert(pid)
                items.append(
                    OpenWindowItem(
                        id: "cgwin-\(pid)-\(idx)-\(rawTitle)",
                        title: rawTitle,
                        appName: appName,
                        pid: pid,
                        windowIndex: idx,
                        appIcon: app.icon,
                        axWindow: nil
                    )
                )
            } else if width >= 200, height >= 200, !(width == 500 && height == 500), !fallbackPIDSet.contains(pid) {
                // Without Screen Recording permission, macOS omits kCGWindowName for other apps;
                // record the app so off-Space windows still appear once per app.
                fallbackPIDSet.insert(pid)
                fallbackPIDs.append(pid)
            }
        }

        for pid in fallbackPIDs where !seenPIDs.contains(pid) {
            guard let app = appByPID[pid] else { continue }
            let appName = app.localizedName ?? "App"
            items.append(
                OpenWindowItem(
                    id: "cgapp-\(pid)-\(appName)",
                    title: appName,
                    appName: appName,
                    pid: pid,
                    windowIndex: 0,
                    appIcon: app.icon,
                    axWindow: nil
                )
            )
        }

        return items
    }

    private static func focusedWindow(of axApp: AXUIElement) -> AXUIElement? {
        var focusedRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, &focusedRef) == .success,
           let focused = focusedRef {
            return (focused as! AXUIElement)
        }

        var windowsRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &windowsRef) == .success,
           let windows = windowsRef as? [AXUIElement],
           let first = windows.first {
            return first
        }
        return nil
    }

    private static func axFrame(of window: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posVal = posRef,
              let sizeVal = sizeRef
        else { return nil }

        var origin = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(posVal as! AXValue, .cgPoint, &origin),
              AXValueGetValue(sizeVal as! AXValue, .cgSize, &size)
        else { return nil }

        return CGRect(origin: origin, size: size)
    }

    private static func setAXPosition(_ point: CGPoint, on window: AXUIElement) {
        var p = point
        if let value = AXValueCreate(.cgPoint, &p) {
            AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value)
        }
    }

    private static func setAXSize(_ size: CGSize, on window: AXUIElement) {
        var s = size
        if let value = AXValueCreate(.cgSize, &s) {
            AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value)
        }
    }

    private static func primaryScreenHeight() -> CGFloat {
        let primary = NSScreen.screens.first { $0.frame.origin == .zero } ?? NSScreen.screens.first
        return primary?.frame.height ?? 0
    }

    private static func screenContaining(axFrame: CGRect?) -> NSScreen? {
        guard let axFrame else { return NSScreen.main }
        let center = CGPoint(x: axFrame.midX, y: axFrame.midY)
        let primaryHeight = primaryScreenHeight()

        return NSScreen.screens.first { screen in
            let quartzScreenFrame = cocoaToQuartzRect(screen.frame, primaryScreenHeight: primaryHeight)
            return quartzScreenFrame.contains(center)
        }
    }
}
