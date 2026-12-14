import AppKit
import ApplicationServices
import Foundation

enum WindowLayoutAction: String, CaseIterable, Identifiable, Sendable {
    // Halves
    case leftHalf
    case rightHalf
    case topHalf
    case bottomHalf

    // Quarters
    case topLeftQuarter
    case topRightQuarter
    case bottomLeftQuarter
    case bottomRightQuarter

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

    // Displays
    case nextDisplay
    case previousDisplay

    var id: String { rawValue }

    nonisolated var isHalfAction: Bool {
        switch self {
        case .leftHalf, .rightHalf, .topHalf, .bottomHalf:
            return true
        default:
            return false
        }
    }

    nonisolated var isDisplayMove: Bool {
        switch self {
        case .nextDisplay, .previousDisplay:
            return true
        default:
            return false
        }
    }

    var title: String {
        switch self {
        case .leftHalf: return "Window: Left Half"
        case .rightHalf: return "Window: Right Half"
        case .topHalf: return "Window: Top Half"
        case .bottomHalf: return "Window: Bottom Half"
        case .topLeftQuarter: return "Window: Top Left Quarter"
        case .topRightQuarter: return "Window: Top Right Quarter"
        case .bottomLeftQuarter: return "Window: Bottom Left Quarter"
        case .bottomRightQuarter: return "Window: Bottom Right Quarter"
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
        case .nextDisplay: return "Window: Next Display"
        case .previousDisplay: return "Window: Previous Display"
        }
    }

    var subtitle: String {
        switch self {
        case .leftHalf: return "Snap active window to left 1/2"
        case .rightHalf: return "Snap active window to right 1/2"
        case .topHalf: return "Snap active window to top 1/2"
        case .bottomHalf: return "Snap active window to bottom 1/2"
        case .topLeftQuarter: return "Snap active window to top-left 1/4"
        case .topRightQuarter: return "Snap active window to top-right 1/4"
        case .bottomLeftQuarter: return "Snap active window to bottom-left 1/4"
        case .bottomRightQuarter: return "Snap active window to bottom-right 1/4"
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
        case .nextDisplay: return "Move active window to next display"
        case .previousDisplay: return "Move active window to previous display"
        }
    }

    var symbolName: String {
        switch self {
        case .leftHalf: return "rectangle.lefthalf.inset.filled"
        case .rightHalf: return "rectangle.righthalf.inset.filled"
        case .topHalf: return "rectangle.tophalf.inset.filled"
        case .bottomHalf: return "rectangle.bottomhalf.inset.filled"
        case .topLeftQuarter: return "rectangle.inset.topleading.filled"
        case .topRightQuarter: return "rectangle.inset.toptrailing.filled"
        case .bottomLeftQuarter: return "rectangle.inset.bottomleading.filled"
        case .bottomRightQuarter: return "rectangle.inset.bottomtrailing.filled"
        case .leftThird, .leftTwoThirds: return "rectangle.leadingthird.inset.filled"
        case .centerThird, .middleThird: return "rectangle.center.inset.filled"
        case .rightThird, .rightTwoThirds: return "rectangle.trailingthird.inset.filled"
        case .topThird, .topTwoThirds: return "rectangle.topthird.inset.filled"
        case .bottomThird, .bottomTwoThirds: return "rectangle.bottomthird.inset.filled"
        case .maximize: return "rectangle.inset.filled"
        case .center: return "viewfinder"
        case .nextDisplay, .previousDisplay: return "rectangle.on.rectangle.angled"
        }
    }

    var keywords: [String] {
        switch self {
        case .leftHalf: return ["left", "half", "1/2", "50", "tile", "snap", "window"]
        case .rightHalf: return ["right", "half", "1/2", "50", "tile", "snap", "window"]
        case .topHalf: return ["top", "half", "1/2", "50", "tile", "snap", "window"]
        case .bottomHalf: return ["bottom", "half", "1/2", "50", "tile", "snap", "window"]
        case .topLeftQuarter: return ["top", "left", "quarter", "1/4", "corner", "tile", "snap", "window"]
        case .topRightQuarter: return ["top", "right", "quarter", "1/4", "corner", "tile", "snap", "window"]
        case .bottomLeftQuarter: return ["bottom", "left", "quarter", "1/4", "corner", "tile", "snap", "window"]
        case .bottomRightQuarter: return ["bottom", "right", "quarter", "1/4", "corner", "tile", "snap", "window"]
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
        case .nextDisplay: return ["next", "display", "monitor", "screen", "move", "window"]
        case .previousDisplay: return ["previous", "prev", "display", "monitor", "screen", "move", "window"]
        }
    }
}

nonisolated struct WindowDisplay: Equatable, Sendable {
    let id: Int
    let frame: CGRect
    let visibleFrame: CGRect
}

nonisolated struct WindowAnchor: Equatable, Sendable {
    enum Axis: Equatable, Sendable { case min, center, max }

    let horizontal: Axis
    let vertical: Axis

    static let topLeading = WindowAnchor(horizontal: .min, vertical: .min)
    static let topTrailing = WindowAnchor(horizontal: .max, vertical: .min)
    static let bottomLeading = WindowAnchor(horizontal: .min, vertical: .max)
    static let bottomTrailing = WindowAnchor(horizontal: .max, vertical: .max)
    static let centered = WindowAnchor(horizontal: .center, vertical: .center)

    func place(_ size: CGSize, in slot: CGRect) -> CGRect {
        func origin(_ axis: Axis, slotMin: CGFloat, slotLength: CGFloat, length: CGFloat) -> CGFloat {
            switch axis {
            case .min: return slotMin
            case .center: return slotMin + floor((slotLength - length) / 2)
            case .max: return slotMin + slotLength - length
            }
        }
        return CGRect(
            x: origin(horizontal, slotMin: slot.minX, slotLength: slot.width, length: size.width),
            y: origin(vertical, slotMin: slot.minY, slotLength: slot.height, length: size.height),
            width: size.width,
            height: size.height
        )
    }
}

nonisolated struct WindowActionRecord: Equatable, Sendable {
    let lastAction: WindowLayoutAction
    let cycleStep: Int
    let screenID: Int
    let observedFrame: CGRect
}

nonisolated struct WindowActionMemory<Key: Hashable> {
    static var driftTolerance: CGFloat { 2.0 }
    static var maxEntries: Int { 64 }

    private var records: [Key: WindowActionRecord] = [:]
    private var lruOrder: [Key] = []

    static func framesMatch(_ lhs: CGRect, _ rhs: CGRect, tolerance: CGFloat = driftTolerance) -> Bool {
        abs(lhs.origin.x - rhs.origin.x) <= tolerance
            && abs(lhs.origin.y - rhs.origin.y) <= tolerance
            && abs(lhs.width - rhs.width) <= tolerance
            && abs(lhs.height - rhs.height) <= tolerance
    }

    func decideCycleStep(
        for key: Key,
        action: WindowLayoutAction,
        currentFrame: CGRect,
        screenID: Int,
        cycleEnabled: Bool
    ) -> Int {
        guard cycleEnabled, action.isHalfAction, let record = records[key] else {
            return 0
        }
        guard Self.framesMatch(currentFrame, record.observedFrame),
              record.lastAction == action,
              record.screenID == screenID
        else {
            return 0
        }
        return (record.cycleStep + 1) % 3
    }

    func rememberedLayout(
        for key: Key,
        currentFrame: CGRect,
        screenID: Int
    ) -> (action: WindowLayoutAction, cycleStep: Int)? {
        guard let record = records[key],
              record.screenID == screenID,
              Self.framesMatch(currentFrame, record.observedFrame)
        else {
            return nil
        }
        return (record.lastAction, record.cycleStep)
    }

    mutating func record(
        key: Key,
        action: WindowLayoutAction,
        cycleStep: Int,
        screenID: Int,
        observedFrame: CGRect
    ) {
        records[key] = WindowActionRecord(
            lastAction: action,
            cycleStep: cycleStep,
            screenID: screenID,
            observedFrame: observedFrame
        )
        lruOrder.removeAll { $0 == key }
        lruOrder.append(key)
        while lruOrder.count > Self.maxEntries {
            let evicted = lruOrder.removeFirst()
            records.removeValue(forKey: evicted)
        }
    }

    mutating func remove(key: Key) {
        records.removeValue(forKey: key)
        lruOrder.removeAll { $0 == key }
    }

    mutating func removeAll(where shouldRemove: (Key) -> Bool) {
        lruOrder.removeAll { key in
            if shouldRemove(key) {
                records.removeValue(forKey: key)
                return true
            }
            return false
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

    private struct AXWindowKey: Hashable {
        let pid: pid_t
        let element: AXUIElement

        static func == (lhs: AXWindowKey, rhs: AXWindowKey) -> Bool {
            lhs.pid == rhs.pid && CFEqual(lhs.element, rhs.element)
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(pid)
            hasher.combine(CFHash(element))
        }
    }

    private static var actionMemory = WindowActionMemory<AXWindowKey>()
    private static var terminationObserverRegistered = false

    private static func ensureTerminationObserver() {
        guard !terminationObserverRegistered else { return }
        terminationObserverRegistered = true
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }
            let pid = app.processIdentifier
            MainActor.assumeIsolated {
                actionMemory.removeAll { $0.pid == pid }
            }
        }
    }

    /// Edge-based rounding ensures adjacent tiles share exact integer boundaries without seams or overlaps.
    nonisolated private static func tileRect(
        xRange: (CGFloat, CGFloat),
        yRange: (CGFloat, CGFloat),
        in visibleRect: CGRect
    ) -> CGRect {
        let minX = (visibleRect.minX + visibleRect.width * xRange.0).rounded()
        let maxX = (visibleRect.minX + visibleRect.width * xRange.1).rounded()
        let minY = (visibleRect.minY + visibleRect.height * yRange.0).rounded()
        let maxY = (visibleRect.minY + visibleRect.height * yRange.1).rounded()
        return CGRect(
            x: minX,
            y: minY,
            width: max(0, maxX - minX),
            height: max(0, maxY - minY)
        )
    }

    nonisolated static func anchor(for action: WindowLayoutAction) -> WindowAnchor {
        switch action {
        case .leftHalf, .leftThird, .leftTwoThirds, .topLeftQuarter,
             .topHalf, .topThird, .topTwoThirds, .maximize,
             .nextDisplay, .previousDisplay:
            return .topLeading
        case .rightHalf, .rightThird, .rightTwoThirds, .topRightQuarter:
            return .topTrailing
        case .bottomHalf, .bottomThird, .bottomTwoThirds, .bottomLeftQuarter:
            return .bottomLeading
        case .bottomRightQuarter:
            return .bottomTrailing
        case .centerThird, .middleThird, .center:
            return .centered
        }
    }

    nonisolated static func clamped(_ rect: CGRect, into bounds: CGRect) -> CGRect {
        let width = min(rect.width, bounds.width)
        let height = min(rect.height, bounds.height)
        let maxOriginX = max(bounds.minX, bounds.maxX - width)
        let maxOriginY = max(bounds.minY, bounds.maxY - height)
        let x = min(max(rect.minX, bounds.minX), maxOriginX)
        let y = min(max(rect.minY, bounds.minY), maxOriginY)
        return CGRect(x: x, y: y, width: width, height: height)
    }

    /// Pure geometry calculation in Quartz/AX top-left coordinates within a visible screen rect.
    nonisolated static func targetFrame(
        for action: WindowLayoutAction,
        in visibleRect: CGRect,
        centerWidthPercent: Int = 75,
        centerHeightPercent: Int = 75,
        cycleStep: Int = 0
    ) -> CGRect {
        let normalizedStep = ((cycleStep % 3) + 3) % 3
        let halfFraction: CGFloat = switch normalizedStep {
        case 1: 1.0 / 3.0
        case 2: 2.0 / 3.0
        default: 0.5
        }

        switch action {
        case .leftHalf:
            return tileRect(xRange: (0, halfFraction), yRange: (0, 1), in: visibleRect)
        case .rightHalf:
            return tileRect(xRange: (1 - halfFraction, 1), yRange: (0, 1), in: visibleRect)
        case .topHalf:
            return tileRect(xRange: (0, 1), yRange: (0, halfFraction), in: visibleRect)
        case .bottomHalf:
            return tileRect(xRange: (0, 1), yRange: (1 - halfFraction, 1), in: visibleRect)

        case .topLeftQuarter:
            return tileRect(xRange: (0, 0.5), yRange: (0, 0.5), in: visibleRect)
        case .topRightQuarter:
            return tileRect(xRange: (0.5, 1), yRange: (0, 0.5), in: visibleRect)
        case .bottomLeftQuarter:
            return tileRect(xRange: (0, 0.5), yRange: (0.5, 1), in: visibleRect)
        case .bottomRightQuarter:
            return tileRect(xRange: (0.5, 1), yRange: (0.5, 1), in: visibleRect)

        case .leftThird:
            return tileRect(xRange: (0, 1.0 / 3.0), yRange: (0, 1), in: visibleRect)
        case .centerThird:
            return tileRect(xRange: (1.0 / 3.0, 2.0 / 3.0), yRange: (0, 1), in: visibleRect)
        case .rightThird:
            return tileRect(xRange: (2.0 / 3.0, 1), yRange: (0, 1), in: visibleRect)
        case .leftTwoThirds:
            return tileRect(xRange: (0, 2.0 / 3.0), yRange: (0, 1), in: visibleRect)
        case .rightTwoThirds:
            return tileRect(xRange: (1.0 / 3.0, 1), yRange: (0, 1), in: visibleRect)

        case .topThird:
            return tileRect(xRange: (0, 1), yRange: (0, 1.0 / 3.0), in: visibleRect)
        case .middleThird:
            return tileRect(xRange: (0, 1), yRange: (1.0 / 3.0, 2.0 / 3.0), in: visibleRect)
        case .bottomThird:
            return tileRect(xRange: (0, 1), yRange: (2.0 / 3.0, 1), in: visibleRect)
        case .topTwoThirds:
            return tileRect(xRange: (0, 1), yRange: (0, 2.0 / 3.0), in: visibleRect)
        case .bottomTwoThirds:
            return tileRect(xRange: (0, 1), yRange: (1.0 / 3.0, 1), in: visibleRect)

        case .maximize, .nextDisplay, .previousDisplay:
            return visibleRect

        case .center:
            let x = visibleRect.origin.x
            let y = visibleRect.origin.y
            let w = visibleRect.width
            let h = visibleRect.height
            let clampedW = CGFloat(min(max(centerWidthPercent, 30), 95)) / 100.0
            let clampedH = CGFloat(min(max(centerHeightPercent, 30), 95)) / 100.0
            let targetW = floor(w * clampedW)
            let targetH = floor(h * clampedH)
            let centeredX = x + floor((w - targetW) / 2)
            let centeredY = y + floor((h - targetH) / 2)
            return CGRect(x: centeredX, y: centeredY, width: targetW, height: targetH)
        }
    }

    nonisolated static func orderedDisplays(_ displays: [WindowDisplay]) -> [WindowDisplay] {
        displays.sorted { lhs, rhs in
            if lhs.frame.minX != rhs.frame.minX {
                return lhs.frame.minX < rhs.frame.minX
            }
            if lhs.frame.minY != rhs.frame.minY {
                return lhs.frame.minY < rhs.frame.minY
            }
            return lhs.id < rhs.id
        }
    }

    nonisolated static func displayContaining(frame: CGRect?, in displays: [WindowDisplay]) -> WindowDisplay? {
        guard !displays.isEmpty else { return nil }
        guard let frame else { return displays.first }
        let center = CGPoint(x: frame.midX, y: frame.midY)
        if let containing = displays.first(where: { $0.frame.contains(center) }) {
            return containing
        }
        return displays.max { lhs, rhs in
            let lhsArea = lhs.frame.intersection(frame)
            let rhsArea = rhs.frame.intersection(frame)
            let lhsSize = lhsArea.isNull ? 0 : lhsArea.width * lhsArea.height
            let rhsSize = rhsArea.isNull ? 0 : rhsArea.width * rhsArea.height
            return lhsSize < rhsSize
        }
    }

    nonisolated static func destinationDisplay(
        from source: WindowDisplay,
        direction: Int,
        in displays: [WindowDisplay]
    ) -> WindowDisplay? {
        let ordered = orderedDisplays(displays)
        guard ordered.count > 1,
              let index = ordered.firstIndex(where: { $0.id == source.id })
        else { return nil }
        let count = ordered.count
        let targetIndex = ((index + direction) % count + count) % count
        return ordered[targetIndex]
    }

    nonisolated static func displayMoveTargetFrame(
        currentFrame: CGRect,
        from source: WindowDisplay,
        to destination: WindowDisplay,
        rememberedLayout: (action: WindowLayoutAction, cycleStep: Int)? = nil,
        centerWidthPercent: Int = 75,
        centerHeightPercent: Int = 75
    ) -> (frame: CGRect, anchor: WindowAnchor) {
        if let remembered = rememberedLayout {
            let frame = targetFrame(
                for: remembered.action,
                in: destination.visibleFrame,
                centerWidthPercent: centerWidthPercent,
                centerHeightPercent: centerHeightPercent,
                cycleStep: remembered.cycleStep
            )
            return (frame, anchor(for: remembered.action))
        }

        let src = source.visibleFrame
        let dst = destination.visibleFrame
        let relX = src.width > 0 ? (currentFrame.minX - src.minX) / src.width : 0
        let relY = src.height > 0 ? (currentFrame.minY - src.minY) / src.height : 0
        let relW = src.width > 0 ? currentFrame.width / src.width : 1
        let relH = src.height > 0 ? currentFrame.height / src.height : 1

        let rawW = min((relW * dst.width).rounded(), dst.width)
        let rawH = min((relH * dst.height).rounded(), dst.height)
        let rawX = (dst.minX + relX * dst.width).rounded()
        let rawY = (dst.minY + relY * dst.height).rounded()
        let frame = clamped(CGRect(x: rawX, y: rawY, width: rawW, height: rawH), into: dst)
        return (frame, .topLeading)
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
        centerHeightPercent: Int = 75,
        cycleHalves: Bool = true
    ) -> Bool {
        guard isAccessibilityTrusted() else {
            requestAccessibilityPermission()
            return false
        }

        ensureTerminationObserver()

        let app = targetApp ?? NSWorkspace.shared.frontmostApplication
        guard let pid = app?.processIdentifier else { return false }

        let axApp = AXUIElementCreateApplication(pid)
        guard let window = focusedWindow(of: axApp) else { return false }

        let displays = snapshotDisplays()
        guard !displays.isEmpty else { return false }

        let currentFrame = axFrame(of: window)
        guard let sourceDisplay = displayContaining(frame: currentFrame, in: displays) else {
            return false
        }

        let key = AXWindowKey(pid: pid, element: window)

        if action.isDisplayMove {
            let direction = action == .nextDisplay ? 1 : -1
            guard let destination = destinationDisplay(from: sourceDisplay, direction: direction, in: displays) else {
                app?.activate(options: [])
                return false
            }

            let remembered = currentFrame.flatMap {
                actionMemory.rememberedLayout(for: key, currentFrame: $0, screenID: sourceDisplay.id)
            }
            let effectiveFrame = currentFrame ?? sourceDisplay.visibleFrame
            let (target, placementAnchor) = displayMoveTargetFrame(
                currentFrame: effectiveFrame,
                from: sourceDisplay,
                to: destination,
                rememberedLayout: remembered,
                centerWidthPercent: centerWidthPercent,
                centerHeightPercent: centerHeightPercent
            )

            let observed = writeFrame(target, anchor: placementAnchor, in: destination.visibleFrame, on: window)
            if let remembered {
                actionMemory.record(
                    key: key,
                    action: remembered.action,
                    cycleStep: remembered.cycleStep,
                    screenID: destination.id,
                    observedFrame: observed ?? target
                )
            } else {
                actionMemory.remove(key: key)
            }

            app?.activate(options: [])
            return true
        }

        let step = currentFrame.map {
            actionMemory.decideCycleStep(
                for: key,
                action: action,
                currentFrame: $0,
                screenID: sourceDisplay.id,
                cycleEnabled: cycleHalves
            )
        } ?? 0

        let target = targetFrame(
            for: action,
            in: sourceDisplay.visibleFrame,
            centerWidthPercent: centerWidthPercent,
            centerHeightPercent: centerHeightPercent,
            cycleStep: step
        )
        let placementAnchor = anchor(for: action)
        let observed = writeFrame(target, anchor: placementAnchor, in: sourceDisplay.visibleFrame, on: window)

        actionMemory.record(
            key: key,
            action: action,
            cycleStep: step,
            screenID: sourceDisplay.id,
            observedFrame: observed ?? target
        )

        app?.activate(options: [])
        return true
    }

    private static func writeFrame(
        _ target: CGRect,
        anchor: WindowAnchor,
        in visibleRect: CGRect,
        on window: AXUIElement
    ) -> CGRect? {
        // Move -> Resize -> Move helps prevent macOS clamping windows near display edges
        setAXPosition(target.origin, on: window)
        setAXSize(target.size, on: window)
        setAXPosition(target.origin, on: window)

        guard let observed = axFrame(of: window) else { return nil }

        // If the app refused to shrink to target.size, re-anchor its actual size to the target edge
        if abs(observed.width - target.width) > 1 || abs(observed.height - target.height) > 1 {
            let reanchored = clamped(anchor.place(observed.size, in: target), into: visibleRect)
            if abs(reanchored.origin.x - observed.origin.x) > 1 || abs(reanchored.origin.y - observed.origin.y) > 1 {
                setAXPosition(reanchored.origin, on: window)
                return axFrame(of: window) ?? observed
            }
        }
        return observed
    }

    private static func snapshotDisplays() -> [WindowDisplay] {
        let primaryHeight = primaryScreenHeight()
        return NSScreen.screens.map { screen in
            let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.intValue ?? 0
            return WindowDisplay(
                id: id,
                frame: cocoaToQuartzRect(screen.frame, primaryScreenHeight: primaryHeight),
                visibleFrame: cocoaToQuartzRect(screen.visibleFrame, primaryScreenHeight: primaryHeight)
            )
        }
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
}
