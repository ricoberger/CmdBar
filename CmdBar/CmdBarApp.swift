import AppKit
import Carbon.HIToolbox
import SwiftUI

@main
struct CmdBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var panel: FloatingPanel?
    private var settingsWindow: NSWindow?
    private var keyMonitor: Any?

    private let settings = SettingsStore()
    private let appLauncher = AppLauncher()
    private var clipboardStore: ClipboardStore!
    private var clipboardMonitor: ClipboardMonitor!
    private var viewModel: LauncherViewModel!
    private var hotkeyManager: GlobalHotkeyManager!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        clipboardStore = ClipboardStore(retentionDays: settings.clipboardRetentionDays)
        clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        clipboardMonitor.start()

        viewModel = LauncherViewModel(
            settings: settings,
            appLauncher: appLauncher,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )
        viewModel.onDismiss = { [weak self] in
            self?.hideLauncher()
        }
        viewModel.onOpenSettings = { [weak self] in
            self?.openSettings()
        }

        setupStatusBar()
        setupPanel()

        hotkeyManager = GlobalHotkeyManager { [weak self] in
            self?.toggleLauncher()
        }
        hotkeyManager.register(hotkey: settings.hotkey)

        settings.onHotkeyChanged = { [weak self] newHotkey in
            self?.hotkeyManager.register(hotkey: newHotkey)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        clipboardMonitor?.stop()
        hotkeyManager?.unregister()
        removeKeyMonitor()
    }

    // MARK: - Status Bar

    private func setupStatusBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium, scale: .medium)
            let image = NSImage(systemSymbolName: "command", accessibilityDescription: "CmdBar")?
                .withSymbolConfiguration(config)
            image?.isTemplate = true
            button.image = image
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Open CmdBar", action: #selector(menuOpenLauncher), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(menuOpenSettings), keyEquivalent: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Refresh Applications", action: #selector(menuRefreshApps), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit CmdBar", action: #selector(menuQuit), keyEquivalent: "q"))

        for menuItem in menu.items {
            menuItem.target = self
        }

        item.menu = menu
        self.statusItem = item
    }

    @objc private func menuOpenLauncher() {
        showLauncher()
    }

    @objc private func menuOpenSettings() {
        openSettings()
    }

    @objc private func menuRefreshApps() {
        appLauncher.refresh()
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }

    // MARK: - Floating Panel

    private func setupPanel() {
        let panel = FloatingPanel(contentRect: NSRect(x: 0, y: 0, width: 680, height: 460))
        panel.contentView = NSHostingView(rootView: LauncherView(viewModel: viewModel))
        panel.onDismiss = { [weak self] in
            self?.hideLauncher()
        }
        self.panel = panel
    }

    private func toggleLauncher() {
        if panel?.isVisible == true {
            hideLauncher()
        } else {
            showLauncher()
        }
    }

    private func showLauncher() {
        guard let panel else { return }

        let currentFrontmost = NSWorkspace.shared.frontmostApplication
        let previousApp = (currentFrontmost?.bundleIdentifier == Bundle.main.bundleIdentifier) ? nil : currentFrontmost
        viewModel.prepareForShow(previousApp: previousApp)

        panel.positionOnActiveScreen()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        installKeyMonitor()
    }

    private func hideLauncher() {
        removeKeyMonitor()
        panel?.orderOut(nil)
    }

    // MARK: - Keyboard Navigation

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.panel?.isKeyWindow == true else { return event }

            let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

            switch Int(event.keyCode) {
            case kVK_Escape:
                if self.viewModel.activeRootCommand != nil {
                    self.viewModel.exitToRoot()
                } else if !self.viewModel.query.isEmpty {
                    self.viewModel.query = ""
                } else {
                    self.hideLauncher()
                }
                return nil

            case kVK_DownArrow:
                self.viewModel.moveSelection(delta: 1)
                return nil

            case kVK_UpArrow:
                self.viewModel.moveSelection(delta: -1)
                return nil

            case kVK_ANSI_N where mods == .control:
                self.viewModel.moveSelection(delta: 1)
                return nil

            case kVK_ANSI_P where mods == .control:
                self.viewModel.moveSelection(delta: -1)
                return nil

            case kVK_Return, kVK_ANSI_KeypadEnter:
                let copyOnly = mods.contains(.command)
                self.viewModel.executeSelected(copyOnly: copyOnly)
                return nil

            case kVK_Delete where mods.contains(.command) || mods.contains(.control):
                if self.viewModel.selectedResult?.isDeletableClipboardEntry == true {
                    self.viewModel.deleteSelectedClipboardEntry()
                    return nil
                }
                return event

            case kVK_ANSI_R where mods == .command:
                self.viewModel.regenerateRandomString()
                return nil

            case kVK_ANSI_Comma where mods == .command:
                self.hideLauncher()
                self.openSettings()
                return nil

            default:
                return event
            }
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    // MARK: - Settings Window

    private func openSettings() {
        if let window = settingsWindow {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 680, height: 460),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "CmdBar Settings"
        window.toolbarStyle = .unified
        window.minSize = NSSize(width: 620, height: 400)
        window.center()
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: SettingsView(settings: settings, clipboardStore: clipboardStore)
        )
        self.settingsWindow = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
