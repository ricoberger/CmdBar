import AppKit
import ApplicationServices
import Foundation

struct MenuBarItem: Identifiable {
    let id: String
    let title: String
    let menuPath: [String]
    let shortcutDisplay: String?
    let pid: pid_t
    let axElement: AXUIElement?

    var subtitle: String {
        menuPath.joined(separator: " › ")
    }

    var fullPath: String {
        (menuPath + [title]).joined(separator: " › ")
    }
}

enum MenuBarLoadResult {
    case success(items: [MenuBarItem], appName: String, appIcon: NSImage?)
    case permissionDenied
    case noTargetApp
    case noMenuItems(appName: String)
}

struct MenuBar {
    static let maxDepth = 4
    static let maxItems = 1500
    static let timeBudget: TimeInterval = 1.5

    /// Index enabled leaf menu bar items for the given target application.
    static func listMenuItems(for targetApp: NSRunningApplication?) -> MenuBarLoadResult {
        guard Windows.isAccessibilityTrusted() else {
            return .permissionDenied
        }

        guard let app = targetApp,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              !app.isTerminated
        else {
            return .noTargetApp
        }

        let appName = app.localizedName ?? "App"
        let pid = app.processIdentifier
        let axApp = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(axApp, 0.5)

        guard let menuBar = copyElementAttribute(kAXMenuBarAttribute as CFString, from: axApp) else {
            return .noMenuItems(appName: appName)
        }

        let topLevelItems = copyChildren(of: menuBar)
        guard !topLevelItems.isEmpty else {
            return .noMenuItems(appName: appName)
        }

        var results: [MenuBarItem] = []
        results.reserveCapacity(128)
        let deadline = CFAbsoluteTimeGetCurrent() + timeBudget

        for (index, barItem) in topLevelItems.enumerated() {
            if results.count >= maxItems || CFAbsoluteTimeGetCurrent() >= deadline {
                break
            }

            let rawTitle = copyStringAttribute(kAXTitleAttribute as CFString, from: barItem)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            // Skip the Apple menu (always index 0 on macOS).
            if index == 0 && (rawTitle.isEmpty || rawTitle == "Apple" || rawTitle == "") {
                continue
            }
            if rawTitle.isEmpty {
                continue
            }

            let children = copyChildren(of: barItem)
            guard let topMenu = children.first(where: { copyRole(of: $0) == (kAXMenuRole as String) }) ?? children.first else {
                continue
            }

            walkMenu(
                topMenu,
                path: [rawTitle],
                depth: 1,
                pid: pid,
                deadline: deadline,
                results: &results
            )
        }

        if results.isEmpty {
            return .noMenuItems(appName: appName)
        }
        return .success(items: results, appName: appName, appIcon: app.icon)
    }

    /// Activate the target app and press the menu item, falling back to re-walking the path if stale.
    static func trigger(_ item: MenuBarItem, targetApp: NSRunningApplication?) {
        targetApp?.activate()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            if let element = item.axElement,
               AXUIElementPerformAction(element, kAXPressAction as CFString) == .success {
                return
            }

            if let freshElement = findMenuItem(pid: item.pid, menuPath: item.menuPath, title: item.title) {
                _ = AXUIElementPerformAction(freshElement, kAXPressAction as CFString)
            }
        }
    }

    /// Format an AX menu item keyboard shortcut into standard macOS notation (e.g. `⌘⇧N`).
    ///
    /// `AXMenuItemCmdModifiers` uses Carbon/HIView menu modifier flags:
    /// - bit 0 (`1`): Shift (`⇧`)
    /// - bit 1 (`2`): Option (`⌥`)
    /// - bit 2 (`4`): Control (`⌃`)
    /// - bit 3 (`8`): No Command key (Command `⌘` is implied unless bit 3 is set)
    nonisolated static func formatShortcut(
        cmdChar: String?,
        cmdGlyph: Int?,
        modifiers: Int?
    ) -> String? {
        let keyDisplay: String?
        if let glyph = cmdGlyph, let glyphName = glyphDisplayName(glyph) {
            keyDisplay = glyphName
        } else if let char = cmdChar, !char.isEmpty {
            keyDisplay = normalizeCmdChar(char)
        } else {
            keyDisplay = nil
        }

        guard let key = keyDisplay, !key.isEmpty else { return nil }

        let mods = modifiers ?? 0
        var parts: [String] = []
        if mods & (1 << 2) != 0 { parts.append("⌃") }
        if mods & (1 << 1) != 0 { parts.append("⌥") }
        if mods & (1 << 0) != 0 { parts.append("⇧") }
        if mods & (1 << 3) == 0 { parts.append("⌘") }
        parts.append(key)
        return parts.joined()
    }

    // MARK: - Private Traversal Helpers

    private static func walkMenu(
        _ menu: AXUIElement,
        path: [String],
        depth: Int,
        pid: pid_t,
        deadline: CFAbsoluteTime,
        results: inout [MenuBarItem]
    ) {
        guard depth <= maxDepth else { return }

        let children = copyChildren(of: menu)
        for child in children {
            if results.count >= maxItems || CFAbsoluteTimeGetCurrent() >= deadline {
                return
            }

            let title = copyStringAttribute(kAXTitleAttribute as CFString, from: child)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if title.isEmpty {
                continue
            }

            if copyBoolAttribute(kAXEnabledAttribute as CFString, from: child) == false {
                continue
            }

            let childElements = copyChildren(of: child)
            if let submenu = childElements.first(where: { copyRole(of: $0) == (kAXMenuRole as String) }) {
                if depth < maxDepth {
                    walkMenu(
                        submenu,
                        path: path + [title],
                        depth: depth + 1,
                        pid: pid,
                        deadline: deadline,
                        results: &results
                    )
                }
                continue
            }

            let cmdChar = copyStringAttribute("AXMenuItemCmdChar" as CFString, from: child)
            let cmdGlyph = copyIntAttribute("AXMenuItemCmdGlyph" as CFString, from: child)
            let cmdModifiers = copyIntAttribute("AXMenuItemCmdModifiers" as CFString, from: child)
            let shortcut = formatShortcut(cmdChar: cmdChar, cmdGlyph: cmdGlyph, modifiers: cmdModifiers)

            let fullPath = (path + [title]).joined(separator: " › ")
            let item = MenuBarItem(
                id: "menubar-\(pid)-\(results.count)-\(fullPath)",
                title: title,
                menuPath: path,
                shortcutDisplay: shortcut,
                pid: pid,
                axElement: child
            )
            results.append(item)
        }
    }

    private static func findMenuItem(pid: pid_t, menuPath: [String], title: String) -> AXUIElement? {
        guard !menuPath.isEmpty else { return nil }

        let axApp = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(axApp, 0.5)

        guard let menuBar = copyElementAttribute(kAXMenuBarAttribute as CFString, from: axApp) else {
            return nil
        }

        let topItems = copyChildren(of: menuBar)
        guard let topBarItem = topItems.first(where: {
            copyStringAttribute(kAXTitleAttribute as CFString, from: $0)?
                .trimmingCharacters(in: .whitespacesAndNewlines) == menuPath[0]
        }) else {
            return nil
        }

        let topChildren = copyChildren(of: topBarItem)
        guard var currentMenu = topChildren.first(where: { copyRole(of: $0) == (kAXMenuRole as String) }) ?? topChildren.first else {
            return nil
        }

        for submenuTitle in menuPath.dropFirst() {
            let items = copyChildren(of: currentMenu)
            guard let match = items.first(where: {
                copyStringAttribute(kAXTitleAttribute as CFString, from: $0)?
                    .trimmingCharacters(in: .whitespacesAndNewlines) == submenuTitle
            }) else {
                return nil
            }
            let subChildren = copyChildren(of: match)
            guard let nextMenu = subChildren.first(where: { copyRole(of: $0) == (kAXMenuRole as String) }) else {
                return nil
            }
            currentMenu = nextMenu
        }

        let leafItems = copyChildren(of: currentMenu)
        return leafItems.first(where: {
            copyStringAttribute(kAXTitleAttribute as CFString, from: $0)?
                .trimmingCharacters(in: .whitespacesAndNewlines) == title
                && copyBoolAttribute(kAXEnabledAttribute as CFString, from: $0) != false
        })
    }

    private static func copyChildren(of element: AXUIElement) -> [AXUIElement] {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &ref) == .success,
              let children = ref as? [AXUIElement]
        else { return [] }
        return children
    }

    private static func copyElementAttribute(_ attribute: CFString, from element: AXUIElement) -> AXUIElement? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &ref) == .success,
              let value = ref,
              CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        return (value as! AXUIElement)
    }

    private static func copyRole(of element: AXUIElement) -> String? {
        copyStringAttribute(kAXRoleAttribute as CFString, from: element)
    }

    private static func copyStringAttribute(_ attribute: CFString, from element: AXUIElement) -> String? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &ref) == .success else { return nil }
        return ref as? String
    }

    private static func copyBoolAttribute(_ attribute: CFString, from element: AXUIElement) -> Bool? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &ref) == .success else { return nil }
        if let boolVal = ref as? Bool { return boolVal }
        if let numVal = ref as? NSNumber { return numVal.boolValue }
        return nil
    }

    private static func copyIntAttribute(_ attribute: CFString, from element: AXUIElement) -> Int? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &ref) == .success else { return nil }
        if let intVal = ref as? Int { return intVal }
        if let numVal = ref as? NSNumber { return numVal.intValue }
        return nil
    }

    nonisolated private static func normalizeCmdChar(_ char: String) -> String {
        switch char {
        case " ": return "Space"
        case "\t": return "⇥"
        case "\r", "\n": return "↩"
        case "\u{1B}": return "⎋"
        case "\u{08}", "\u{7F}": return "⌫"
        default: return char.uppercased()
        }
    }

    /// Maps Carbon/HIView menu glyph codes (`kMenu*Glyph`) to display strings.
    nonisolated private static func glyphDisplayName(_ glyph: Int) -> String? {
        switch glyph {
        case 2: return "⇥"     // kMenuTabRightGlyph
        case 3: return "⇤"     // kMenuTabLeftGlyph
        case 4: return "⌤"     // kMenuEnterGlyph
        case 5: return "⇧"     // kMenuShiftGlyph
        case 6: return "⌃"     // kMenuControlGlyph
        case 7: return "⌥"     // kMenuOptionGlyph
        case 9: return "Space" // kMenuSpaceGlyph
        case 10: return "⌦"    // kMenuDeleteRightGlyph
        case 11: return "↩"    // kMenuReturnGlyph
        case 12: return "↩"    // kMenuReturnR2LGlyph
        case 16: return "⌧"    // kMenuClearGlyph
        case 23: return "⌫"    // kMenuDeleteLeftGlyph
        case 27: return "⎋"    // kMenuEscapeGlyph
        case 28: return "⌧"    // kMenuClearGlyph (alt)
        case 98: return "⇞"    // kMenuPageUpGlyph
        case 99: return "⇟"    // kMenuPageDownGlyph
        case 100: return "←"   // kMenuLeftArrowGlyph
        case 101: return "→"   // kMenuRightArrowGlyph
        case 102: return "↖"   // kMenuNorthwestArrowGlyph / Home
        case 104: return "↑"   // kMenuUpArrowGlyph
        case 105: return "↘"   // kMenuSoutheastArrowGlyph / End
        case 106: return "↓"   // kMenuDownArrowGlyph
        case 107: return "⇟"   // kMenuPageDownGlyph (alt)
        case 111: return "F1"
        case 112: return "F2"
        case 113: return "F3"
        case 114: return "F4"
        case 115: return "F5"
        case 116: return "F6"
        case 117: return "F7"
        case 118: return "F8"
        case 119: return "F9"
        case 120: return "F10"
        case 121: return "F11"
        case 122: return "F12"
        case 135: return "F13"
        case 136: return "F14"
        case 137: return "F15"
        default: return nil
        }
    }
}
