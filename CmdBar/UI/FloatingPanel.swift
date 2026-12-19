import AppKit
import Foundation

/// Floating, borderless spotlight-style panel that can become key without activating the whole app.
final class FloatingPanel: NSPanel {
    var onDismiss: (() -> Void)?
    var suppressDismissOnResignKey: Bool = false

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        animationBehavior = .utilityWindow
        hidesOnDeactivate = false

        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func resignKey() {
        super.resignKey()
        guard !suppressDismissOnResignKey else { return }
        onDismiss?()
    }

    func positionOnScreen(
        preference: DisplayPreference = .primary,
        activeApp: NSRunningApplication? = nil
    ) {
        let screen: NSScreen?
        switch preference {
        case .primary:
            screen = NSScreen.screens.first ?? NSScreen.main

        case .mouse:
            screen = Self.screenForMouse()
                ?? NSScreen.main
                ?? NSScreen.screens.first

        case .activeWindow:
            screen = Self.screenForActiveWindow(of: activeApp)
                ?? NSScreen.main
                ?? Self.screenForMouse()
                ?? NSScreen.screens.first
        }

        guard let screen else { return }
        let visible = screen.visibleFrame
        let x = visible.origin.x + floor((visible.width - frame.width) / 2)
        // Upper third feels natural like Spotlight/Raycast
        let y = visible.origin.y + floor(visible.height * 0.62) - floor(frame.height / 2)
        setFrameOrigin(NSPoint(x: x, y: max(visible.origin.y + 40, y)))
    }

    private static func screenForMouse() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) }
    }

    private static func screenForActiveWindow(of app: NSRunningApplication?) -> NSScreen? {
        guard let pid = app?.processIdentifier,
              let primaryHeight = NSScreen.screens.first?.frame.height,
              let infoList = CGWindowListCopyWindowInfo(
                  [.optionOnScreenOnly, .excludeDesktopElements],
                  kCGNullWindowID
              ) as? [[String: Any]]
        else {
            return nil
        }

        for info in infoList {
            guard let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
                  ownerPID == pid,
                  let layer = info[kCGWindowLayer as String] as? Int,
                  layer == 0,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict),
                  bounds.width >= 50,
                  bounds.height >= 50
            else {
                continue
            }

            let center = CGPoint(x: bounds.midX, y: bounds.midY)
            if let match = NSScreen.screens.first(where: { screen in
                Windows.cocoaToQuartzRect(screen.frame, primaryScreenHeight: primaryHeight).contains(center)
            }) {
                return match
            }
        }
        return nil
    }
}
