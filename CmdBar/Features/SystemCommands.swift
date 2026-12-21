import AppKit
import ApplicationServices
import AudioToolbox
import CoreAudio
import CoreGraphics
import Darwin
import Foundation
import UniformTypeIdentifiers

nonisolated enum AudioDirection: Sendable {
    case output
    case input
}

nonisolated struct AudioDevice: Identifiable, Hashable, Sendable {
    let deviceID: AudioDeviceID
    let uid: String
    let name: String
    let isDefault: Bool

    var id: String { uid }
}

nonisolated struct SystemSettingsPane: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let bundleID: String?
    let bundleURL: URL
    let keywords: [String]
    let symbolName: String?
    let iconContentTypeIdentifier: String?
    let isThirdParty: Bool
}

nonisolated struct SystemConfirmationPrompt: Equatable, Sendable {
    let title: String
    let message: String
    let confirmButton: String
}

nonisolated enum SystemSubcommand: String, CaseIterable, Identifiable, Hashable, Sendable {
    case audioInput
    case audioOutput
    case dismissNotifications
    case ejectAllDisks
    case emptyTrash
    case hideOtherApps
    case lockScreen
    case logOut
    case nextTrack
    case openTrash
    case playPause
    case previousTrack
    case quitAllApps
    case restart
    case settings
    case setVolume
    case showDesktop
    case shutDown
    case sleep
    case sleepDisplays
    case startScreenSaver
    case toggleBluetooth
    case toggleDarkMode
    case toggleHiddenFiles
    case toggleMicrophoneMute
    case toggleMute
    case toggleStageManager
    case unhideAllApps
    case volumeDown
    case volumeUp

    var id: String { rawValue }

    var title: String {
        "System: \(shortTitle)"
    }

    var shortTitle: String {
        switch self {
        case .audioInput: return "Audio Input"
        case .audioOutput: return "Audio Output"
        case .dismissNotifications: return "Dismiss Notifications"
        case .ejectAllDisks: return "Eject All Disks"
        case .emptyTrash: return "Empty Trash"
        case .hideOtherApps: return "Hide All Apps Except Frontmost"
        case .lockScreen: return "Lock Screen"
        case .logOut: return "Log Out"
        case .nextTrack: return "Next Track"
        case .openTrash: return "Open Trash"
        case .playPause: return "Play / Pause"
        case .previousTrack: return "Previous Track"
        case .quitAllApps: return "Quit All Apps"
        case .restart: return "Restart"
        case .settings: return "Settings"
        case .setVolume: return "Set Volume"
        case .showDesktop: return "Show Desktop"
        case .shutDown: return "Shut Down"
        case .sleep: return "Sleep"
        case .sleepDisplays: return "Sleep Displays"
        case .startScreenSaver: return "Start Screen Saver"
        case .toggleBluetooth: return "Toggle Bluetooth"
        case .toggleDarkMode: return "Toggle Dark Mode"
        case .toggleHiddenFiles: return "Toggle Hidden Files"
        case .toggleMicrophoneMute: return "Toggle Microphone Mute"
        case .toggleMute: return "Toggle Mute"
        case .toggleStageManager: return "Toggle Stage Manager"
        case .unhideAllApps: return "Unhide All Hidden Apps"
        case .volumeDown: return "Turn Volume Down"
        case .volumeUp: return "Turn Volume Up"
        }
    }

    var subtitle: String {
        switch self {
        case .audioInput: return "Switch default audio input device"
        case .audioOutput: return "Switch default audio output device"
        case .dismissNotifications: return "Clear visible Notification Center banners"
        case .ejectAllDisks: return "Eject all removable disks and volumes"
        case .emptyTrash: return "Permanently empty the Trash"
        case .hideOtherApps: return "Hide all running apps except the frontmost one"
        case .lockScreen: return "Lock your Mac immediately"
        case .logOut: return "Log out of the current macOS session"
        case .nextTrack: return "Skip to the next media track"
        case .openTrash: return "Open the Trash folder in Finder"
        case .playPause: return "Play or pause current media playback"
        case .previousTrack: return "Return to the previous media track"
        case .quitAllApps: return "Quit all running apps except Finder"
        case .restart: return "Restart your Mac"
        case .settings: return "Search and open macOS System Settings panes"
        case .setVolume: return "Set output volume to a custom percentage"
        case .showDesktop: return "Reveal the desktop via Mission Control"
        case .shutDown: return "Shut down your Mac"
        case .sleep: return "Put your Mac to sleep"
        case .sleepDisplays: return "Put displays to sleep immediately"
        case .startScreenSaver: return "Activate the macOS screen saver"
        case .toggleBluetooth: return "Turn Bluetooth on or off"
        case .toggleDarkMode: return "Switch between Light and Dark appearance"
        case .toggleHiddenFiles: return "Show or hide hidden files in Finder"
        case .toggleMicrophoneMute: return "Mute or unmute default audio input"
        case .toggleMute: return "Mute or unmute default audio output"
        case .toggleStageManager: return "Enable or disable Stage Manager"
        case .unhideAllApps: return "Restore all currently hidden applications"
        case .volumeDown: return "Decrease output volume by 5%"
        case .volumeUp: return "Increase output volume by 5%"
        }
    }

    var systemImage: String {
        switch self {
        case .audioInput: return "mic"
        case .audioOutput: return "speaker.wave.2"
        case .dismissNotifications: return "bell.slash"
        case .ejectAllDisks: return "eject"
        case .emptyTrash: return "trash"
        case .hideOtherApps: return "eye.slash"
        case .lockScreen: return "lock"
        case .logOut: return "rectangle.portrait.and.arrow.right"
        case .nextTrack: return "forward"
        case .openTrash: return "trash"
        case .playPause: return "playpause"
        case .previousTrack: return "backward"
        case .quitAllApps: return "xmark.circle"
        case .restart: return "arrow.clockwise"
        case .settings: return "gearshape"
        case .setVolume: return "slider.horizontal.3"
        case .showDesktop: return "menubar.dock.rectangle"
        case .shutDown: return "power"
        case .sleep: return "moon"
        case .sleepDisplays: return "display"
        case .startScreenSaver: return "sparkles.tv"
        case .toggleBluetooth: return "antenna.radiowaves.left.and.right"
        case .toggleDarkMode: return "circle.lefthalf.filled"
        case .toggleHiddenFiles: return "doc.badge.ellipsis"
        case .toggleMicrophoneMute: return "mic.slash"
        case .toggleMute: return "speaker.slash"
        case .toggleStageManager: return "squares.leading.rectangle"
        case .unhideAllApps: return "eye"
        case .volumeDown: return "speaker.wave.1"
        case .volumeUp: return "speaker.wave.3"
        }
    }

    var keywords: [String] {
        switch self {
        case .audioInput: return ["audio", "input", "microphone", "mic", "sound"]
        case .audioOutput: return ["audio", "output", "speaker", "headphones", "airpods", "sound"]
        case .dismissNotifications: return ["dismiss", "clear", "notifications", "banners", "alerts"]
        case .ejectAllDisks: return ["eject", "unmount", "disk", "drive", "usb", "volume"]
        case .emptyTrash: return ["empty", "trash", "bin", "garbage"]
        case .hideOtherApps: return ["hide", "apps", "other", "frontmost", "focus", "clean"]
        case .lockScreen: return ["lock", "screen", "security"]
        case .logOut: return ["logout", "log out", "sign out"]
        case .nextTrack: return ["next", "track", "skip", "song", "media", "music"]
        case .openTrash: return ["trash", "bin", "garbage", "deleted"]
        case .playPause: return ["play", "pause", "media", "music", "audio", "toggle"]
        case .previousTrack: return ["previous", "prev", "back", "track", "song", "media", "music"]
        case .quitAllApps: return ["quit", "close", "exit", "all", "apps", "applications"]
        case .restart: return ["restart", "reboot"]
        case .settings: return ["settings", "preferences", "system settings", "system preferences", "pane"]
        case .setVolume: return ["set", "volume", "sound", "audio", "level", "percent"]
        case .showDesktop: return ["show", "desktop", "mission control", "wallpaper"]
        case .shutDown: return ["shutdown", "shut down", "power off"]
        case .sleep: return ["sleep", "suspend", "standby"]
        case .sleepDisplays: return ["sleep", "display", "displays", "screen", "monitor", "dim"]
        case .startScreenSaver: return ["screensaver", "screen saver"]
        case .toggleBluetooth: return ["bluetooth", "wireless", "bt", "hardware"]
        case .toggleDarkMode: return ["dark", "light", "appearance", "theme", "mode"]
        case .toggleHiddenFiles: return ["hidden", "dotfiles", "files", "finder", "invisible"]
        case .toggleMicrophoneMute: return ["mute", "unmute", "microphone", "mic", "input", "audio"]
        case .toggleMute: return ["mute", "unmute", "audio", "sound", "volume", "silent"]
        case .toggleStageManager: return ["stage", "manager", "windows", "desktop"]
        case .unhideAllApps: return ["unhide", "show", "restore", "hidden", "apps", "applications"]
        case .volumeDown: return ["volume", "down", "quieter", "lower", "decrease", "sound", "audio"]
        case .volumeUp: return ["volume", "up", "louder", "raise", "increase", "sound", "audio"]
        }
    }

    var audioDirection: AudioDirection? {
        switch self {
        case .audioOutput: return .output
        case .audioInput: return .input
        default: return nil
        }
    }

    var opensSubView: Bool {
        audioDirection != nil || self == .setVolume || self == .settings
    }

    var confirmationPrompt: SystemConfirmationPrompt? {
        switch self {
        case .emptyTrash:
            return SystemConfirmationPrompt(
                title: "Empty Trash?",
                message: "All items in the Trash will be permanently erased.",
                confirmButton: "Empty Trash"
            )
        case .logOut:
            return SystemConfirmationPrompt(
                title: "Log Out?",
                message: "You will be logged out of your current macOS session.",
                confirmButton: "Log Out"
            )
        case .quitAllApps:
            return SystemConfirmationPrompt(
                title: "Quit All Apps?",
                message: "All open apps except Finder will be asked to quit.",
                confirmButton: "Quit All"
            )
        case .restart:
            return SystemConfirmationPrompt(
                title: "Restart Mac?",
                message: "Your Mac will restart now.",
                confirmButton: "Restart"
            )
        case .shutDown:
            return SystemConfirmationPrompt(
                title: "Shut Down Mac?",
                message: "Your Mac will shut down now.",
                confirmButton: "Shut Down"
            )
        default:
            return nil
        }
    }
}

enum SystemCommandError: LocalizedError {
    case scriptFailed(String)
    case audioUnavailable
    case microphoneMuteUnsupported
    case bluetoothUnavailable
    case accessibilityRequired

    var errorDescription: String? {
        switch self {
        case .scriptFailed(let message):
            return message
        case .audioUnavailable:
            return "Could not access the default audio device."
        case .microphoneMuteUnsupported:
            return "The default microphone does not support software mute."
        case .bluetoothUnavailable:
            return "Could not access the Bluetooth controller."
        case .accessibilityRequired:
            return "Accessibility permission is required to dismiss notifications."
        }
    }
}

enum SystemCommands {
    private static let mediaKeyPlay: Int32 = 16
    private static let mediaKeyNext: Int32 = 17
    private static let mediaKeyPrevious: Int32 = 18

    /// Runs an immediate system command, showing a native confirmation alert first if required.
    /// Returns `nil` if the user cancelled the confirmation dialog, or a status message on completion.
    static func execute(
        _ command: SystemSubcommand,
        frontmostApp: NSRunningApplication? = nil
    ) -> Result<String?, Error> {
        if command == .quitAllApps {
            return quitAllApplications()
        }

        if let prompt = command.confirmationPrompt {
            guard confirm(prompt) else {
                return .success(nil)
            }
        }

        switch command {
        case .audioInput, .audioOutput, .settings, .setVolume:
            return .success(nil)

        case .lockScreen:
            lockScreen()
            return .success("Locked screen")

        case .sleep:
            runTool("/usr/bin/pmset", arguments: ["sleepnow"])
            return .success("Putting Mac to sleep")

        case .sleepDisplays:
            runTool("/usr/bin/pmset", arguments: ["displaysleepnow"])
            return .success("Sleeping displays")

        case .startScreenSaver:
            let url = URL(fileURLWithPath: "/System/Library/CoreServices/ScreenSaverEngine.app")
            NSWorkspace.shared.open(url)
            return .success("Started screen saver")

        case .playPause:
            postMediaKey(mediaKeyPlay)
            return .success("Toggled playback")

        case .nextTrack:
            postMediaKey(mediaKeyNext)
            return .success("Next track")

        case .previousTrack:
            postMediaKey(mediaKeyPrevious)
            return .success("Previous track")

        case .volumeUp:
            return stepOutputVolume(by: 5).map { "Volume set to \($0)%" }

        case .volumeDown:
            return stepOutputVolume(by: -5).map { "Volume set to \($0)%" }

        case .showDesktop:
            showDesktop()
            return .success("Toggled desktop")

        case .toggleDarkMode:
            return runAppleScript(
                #"tell application "System Events" to tell appearance preferences to set dark mode to not dark mode"#
            ).map { _ in "Toggled dark mode" }

        case .toggleStageManager:
            let enabled = toggleStageManager()
            return .success(enabled ? "Stage Manager on" : "Stage Manager off")

        case .hideOtherApps:
            let count = hideAllAppsExceptFrontmost(frontmostApp: frontmostApp)
            if count == 0 {
                return .success("No other apps to hide")
            }
            return .success("Hid \(count) app\(count == 1 ? "" : "s")")

        case .unhideAllApps:
            let count = unhideAllHiddenApps()
            if count == 0 {
                return .success("No hidden apps")
            }
            return .success("Unhid \(count) app\(count == 1 ? "" : "s")")

        case .quitAllApps:
            return .success(nil)

        case .dismissNotifications:
            return dismissNotifications().map { count in
                if count == 0 {
                    return "No notifications to dismiss"
                }
                return "Dismissed \(count) notification\(count == 1 ? "" : "s")"
            }

        case .openTrash:
            let trashURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
            NSWorkspace.shared.open(trashURL)
            return .success("Opened Trash")

        case .toggleHiddenFiles:
            let showing = toggleHiddenFiles()
            return .success(showing ? "Hidden files on" : "Hidden files off")

        case .toggleBluetooth:
            return toggleBluetooth().map { enabled in
                enabled ? "Bluetooth on" : "Bluetooth off"
            }

        case .toggleMute:
            return toggleMute().map { muted in
                muted ? "Muted audio" : "Unmuted audio"
            }

        case .toggleMicrophoneMute:
            return toggleMicrophoneMute().map { muted in
                muted ? "Muted microphone" : "Unmuted microphone"
            }

        case .ejectAllDisks:
            let count = ejectAllRemovableDisks()
            if count == 0 {
                return .success("No ejectable disks found")
            }
            return .success("Ejected \(count) disk\(count == 1 ? "" : "s")")

        case .emptyTrash:
            return runAppleScript(
                #"tell application "Finder" to empty the trash"#
            ).map { _ in "Emptied Trash" }

        case .logOut:
            return runAppleScript(
                #"tell application "System Events" to log out"#
            ).map { _ in "Logging out" }

        case .restart:
            return runAppleScript(
                #"tell application "System Events" to restart"#
            ).map { _ in "Restarting" }

        case .shutDown:
            return runAppleScript(
                #"tell application "System Events" to shut down"#
            ).map { _ in "Shutting down" }
        }
    }

    private static func confirm(_ prompt: SystemConfirmationPrompt) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = prompt.title
        alert.informativeText = prompt.message
        alert.addButton(withTitle: prompt.confirmButton)
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn
    }

    private static func lockScreen() {
        typealias LockFunc = @convention(c) () -> Void
        let path = "/System/Library/PrivateFrameworks/login.framework/Versions/Current/login"
        if let handle = dlopen(path, RTLD_LAZY) {
            defer { dlclose(handle) }
            if let sym = dlsym(handle, "SACLockScreenImmediate") {
                let lock = unsafeBitCast(sym, to: LockFunc.self)
                lock()
                return
            }
        }
        runTool("/usr/bin/pmset", arguments: ["displaysleepnow"])
    }

    private static func postMediaKey(_ key: Int32) {
        func send(down: Bool) {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0x0A00 : 0x0B00)
            let state: Int32 = down ? 0x0A : 0x0B
            let data1 = Int((key << 16) | (state << 8))
            let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: flags,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            )
            event?.cgEvent?.post(tap: .cgSessionEventTap)
        }
        send(down: true)
        send(down: false)
    }

    private static func showDesktop() {
        typealias CoreDockSendNotificationFunc = @convention(c) (CFString, UnsafeMutableRawPointer?) -> Void
        let paths = [
            "/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/HIServices",
            "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices",
        ]
        for path in paths {
            if let handle = dlopen(path, RTLD_LAZY) {
                defer { dlclose(handle) }
                if let sym = dlsym(handle, "CoreDockSendNotification") {
                    let send = unsafeBitCast(sym, to: CoreDockSendNotificationFunc.self)
                    send("com.apple.showdesktop.awake" as CFString, nil)
                    return
                }
            }
        }
        runTool("/usr/bin/open", arguments: ["-a", "Mission Control", "--args", "1"])
    }

    private static func toggleStageManager() -> Bool {
        let domain = "com.apple.WindowManager" as CFString
        let key = "GloballyEnabled" as CFString
        let current = (CFPreferencesCopyAppValue(key, domain) as? Bool) ?? false
        let next = !current
        CFPreferencesSetAppValue(key, next as CFBoolean, domain)
        CFPreferencesAppSynchronize(domain)
        return next
    }

    private static func toggleHiddenFiles() -> Bool {
        let domain = "com.apple.finder" as CFString
        let key = "AppleShowAllFiles" as CFString
        let current: Bool
        if let boolVal = CFPreferencesCopyAppValue(key, domain) as? Bool {
            current = boolVal
        } else if let strVal = CFPreferencesCopyAppValue(key, domain) as? String {
            current = ["YES", "TRUE", "1"].contains(strVal.uppercased())
        } else {
            current = false
        }
        let next = !current
        CFPreferencesSetAppValue(key, next as CFBoolean, domain)
        CFPreferencesAppSynchronize(domain)
        runTool("/usr/bin/killall", arguments: ["Finder"])
        return next
    }

    private static func hideAllAppsExceptFrontmost(frontmostApp: NSRunningApplication?) -> Int {
        let currentPID = NSRunningApplication.current.processIdentifier
        let keepPID = (frontmostApp ?? NSWorkspace.shared.frontmostApplication)?.processIdentifier
        var hiddenCount = 0
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular,
                  !app.isHidden,
                  app.processIdentifier != currentPID,
                  app.processIdentifier != keepPID
            else {
                continue
            }
            if app.hide() {
                hiddenCount += 1
            }
        }
        return hiddenCount
    }

    private static func unhideAllHiddenApps() -> Int {
        var unhiddenCount = 0
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular, app.isHidden else { continue }
            if app.unhide() {
                unhiddenCount += 1
            }
        }
        return unhiddenCount
    }

    private static func quitAllApplications() -> Result<String?, Error> {
        let currentPID = NSRunningApplication.current.processIdentifier
        let targets = NSWorkspace.shared.runningApplications.filter { app in
            app.activationPolicy == .regular
                && app.processIdentifier != currentPID
                && app.bundleIdentifier != "com.apple.finder"
        }

        guard !targets.isEmpty else {
            return .success("No apps to quit")
        }

        let prompt = SystemConfirmationPrompt(
            title: "Quit All Apps?",
            message: "This will quit \(targets.count) open app\(targets.count == 1 ? "" : "s"). Apps with unsaved changes will prompt you to save.",
            confirmButton: "Quit All"
        )
        guard confirm(prompt) else {
            return .success(nil)
        }

        var quitCount = 0
        for app in targets {
            if app.terminate() {
                quitCount += 1
            }
        }
        return .success("Quitting \(quitCount) app\(quitCount == 1 ? "" : "s")")
    }

    private static func dismissNotifications() -> Result<Int, Error> {
        guard AXIsProcessTrusted() else {
            return .failure(SystemCommandError.accessibilityRequired)
        }

        let ncApps = NSWorkspace.shared.runningApplications.filter {
            $0.bundleIdentifier == "com.apple.notificationcenterui"
        }
        guard let ncApp = ncApps.first else {
            return .success(0)
        }

        let appElement = AXUIElementCreateApplication(ncApp.processIdentifier)
        var windowsValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsValue) == .success,
              let windows = windowsValue as? [AXUIElement]
        else {
            return .success(0)
        }

        var dismissed = 0
        for window in windows {
            dismissed += dismissNotificationsInElement(window, depth: 0)
        }
        return .success(dismissed)
    }

    private static func dismissNotificationsInElement(_ element: AXUIElement, depth: Int) -> Int {
        guard depth < 12 else { return 0 }

        var actionsValue: CFArray?
        if AXUIElementCopyActionNames(element, &actionsValue) == .success,
           let actions = actionsValue as? [String]
        {
            if let clearAction = actions.first(where: { $0.contains("Clear All") }) {
                if AXUIElementPerformAction(element, clearAction as CFString) == .success {
                    return 1
                }
            }
            if let closeAction = actions.first(where: { $0.contains("Close") }) {
                if AXUIElementPerformAction(element, closeAction as CFString) == .success {
                    return 1
                }
            }
        }

        var childrenValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenValue) == .success,
              let children = childrenValue as? [AXUIElement]
        else {
            return 0
        }

        var count = 0
        for child in children {
            count += dismissNotificationsInElement(child, depth: depth + 1)
        }
        return count
    }

    private static func toggleBluetooth() -> Result<Bool, Error> {
        typealias GetPowerStateFunc = @convention(c) () -> Int32
        typealias SetPowerStateFunc = @convention(c) (Int32) -> Void

        let path = "/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth"
        guard let handle = dlopen(path, RTLD_LAZY) else {
            return .failure(SystemCommandError.bluetoothUnavailable)
        }
        defer { dlclose(handle) }

        guard let getSym = dlsym(handle, "IOBluetoothPreferenceGetControllerPowerState"),
              let setSym = dlsym(handle, "IOBluetoothPreferenceSetControllerPowerState")
        else {
            return .failure(SystemCommandError.bluetoothUnavailable)
        }

        let getState = unsafeBitCast(getSym, to: GetPowerStateFunc.self)
        let setState = unsafeBitCast(setSym, to: SetPowerStateFunc.self)
        let nextState: Int32 = getState() == 0 ? 1 : 0
        setState(nextState)
        return .success(nextState != 0)
    }

    private static func runTool(_ executable: String, arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        try? process.run()
    }

    private static func runAppleScript(_ source: String) -> Result<Void, Error> {
        guard let script = NSAppleScript(source: source) else {
            return .failure(SystemCommandError.scriptFailed("Failed to compile AppleScript."))
        }
        var errorDict: NSDictionary?
        script.executeAndReturnError(&errorDict)
        if let errorDict {
            let message = (errorDict[NSAppleScript.errorBriefMessage] as? String)
                ?? (errorDict[NSAppleScript.errorMessage] as? String)
                ?? "System command failed."
            return .failure(SystemCommandError.scriptFailed(message))
        }
        return .success(())
    }

    private static func ejectAllRemovableDisks() -> Int {
        let keys: [URLResourceKey] = [.volumeIsEjectableKey, .volumeIsRemovableKey]
        guard let volumes = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) else {
            return 0
        }

        var ejected = 0
        for url in volumes {
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            if values.volumeIsEjectable == true || values.volumeIsRemovable == true {
                if (try? NSWorkspace.shared.unmountAndEjectDevice(at: url)) != nil {
                    ejected += 1
                }
            }
        }
        return ejected
    }

    // MARK: - CoreAudio

    nonisolated static func audioDevices(direction: AudioDirection) -> [AudioDevice] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize
        ) == noErr, dataSize > 0 else {
            return []
        }

        let count = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var deviceIDs = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize,
            &deviceIDs
        ) == noErr else {
            return []
        }

        let defaultID = defaultAudioDeviceID(direction: direction)
        let scope: AudioObjectPropertyScope = direction == .output
            ? kAudioDevicePropertyScopeOutput
            : kAudioDevicePropertyScopeInput

        var devices: [AudioDevice] = []
        for id in deviceIDs {
            guard hasAudioStreams(deviceID: id, scope: scope),
                  let name = audioStringProperty(deviceID: id, selector: kAudioObjectPropertyName),
                  let uid = audioStringProperty(deviceID: id, selector: kAudioDevicePropertyDeviceUID)
            else {
                continue
            }
            devices.append(
                AudioDevice(
                    deviceID: id,
                    uid: uid,
                    name: name,
                    isDefault: id == defaultID
                )
            )
        }

        return devices.sorted { lhs, rhs in
            if lhs.isDefault != rhs.isDefault {
                return lhs.isDefault
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    nonisolated static func setDefaultAudioDevice(_ deviceID: AudioDeviceID, direction: AudioDirection) -> Bool {
        var targetID = deviceID
        var address = AudioObjectPropertyAddress(
            mSelector: direction == .output
                ? kAudioHardwarePropertyDefaultOutputDevice
                : kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        return AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            size,
            &targetID
        ) == noErr
    }

    nonisolated static func steppedVolumePercent(current: Int, delta: Int) -> Int {
        let clamped = min(100, max(0, current))
        guard delta != 0 else { return clamped }
        let step = abs(delta)
        if delta > 0 {
            return min(100, ((clamped / step) + 1) * step)
        } else {
            let next = clamped % step == 0 ? clamped - step : (clamped / step) * step
            return max(0, next)
        }
    }

    nonisolated static func currentOutputVolumePercent() -> Int? {
        guard let deviceID = defaultAudioDeviceID(direction: .output) else {
            return nil
        }

        var virtualAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &virtualAddress) {
            var volume: Float32 = 0
            var size = UInt32(MemoryLayout<Float32>.size)
            if AudioObjectGetPropertyData(deviceID, &virtualAddress, 0, nil, &size, &volume) == noErr {
                return min(100, max(0, Int((volume * 100).rounded())))
            }
        }

        let candidateElements: [AudioObjectPropertyElement] = [
            kAudioObjectPropertyElementMain,
            1,
        ]
        for element in candidateElements {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            guard AudioObjectHasProperty(deviceID, &address) else { continue }
            var volume: Float32 = 0
            var size = UInt32(MemoryLayout<Float32>.size)
            if AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &volume) == noErr {
                return min(100, max(0, Int((volume * 100).rounded())))
            }
        }
        return nil
    }

    nonisolated static func setOutputVolume(percent: Int) -> Result<Int, Error> {
        guard let deviceID = defaultAudioDeviceID(direction: .output) else {
            return .failure(SystemCommandError.audioUnavailable)
        }

        let clamped = min(100, max(0, percent))
        var scalar = Float32(clamped) / 100.0
        let size = UInt32(MemoryLayout<Float32>.size)

        var didSet = false
        var virtualAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &virtualAddress),
           AudioObjectSetPropertyData(deviceID, &virtualAddress, 0, nil, size, &scalar) == noErr
        {
            didSet = true
        } else {
            for element: AudioObjectPropertyElement in [kAudioObjectPropertyElementMain, 1, 2] {
                var address = AudioObjectPropertyAddress(
                    mSelector: kAudioDevicePropertyVolumeScalar,
                    mScope: kAudioDevicePropertyScopeOutput,
                    mElement: element
                )
                guard AudioObjectHasProperty(deviceID, &address) else { continue }
                if AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &scalar) == noErr {
                    didSet = true
                }
            }
        }

        guard didSet else {
            return .failure(SystemCommandError.audioUnavailable)
        }

        if clamped > 0 {
            setMuteState(false, deviceID: deviceID, scope: kAudioDevicePropertyScopeOutput)
        }
        return .success(clamped)
    }

    nonisolated static func stepOutputVolume(by delta: Int) -> Result<Int, Error> {
        guard let current = currentOutputVolumePercent() else {
            return .failure(SystemCommandError.audioUnavailable)
        }
        let target = steppedVolumePercent(current: current, delta: delta)
        return setOutputVolume(percent: target)
    }

    nonisolated static func toggleMute() -> Result<Bool, Error> {
        guard let deviceID = defaultAudioDeviceID(direction: .output) else {
            return .failure(SystemCommandError.audioUnavailable)
        }
        return toggleMute(deviceID: deviceID, scope: kAudioDevicePropertyScopeOutput, unsupportedError: .audioUnavailable)
    }

    nonisolated static func toggleMicrophoneMute() -> Result<Bool, Error> {
        guard let deviceID = defaultAudioDeviceID(direction: .input) else {
            return .failure(SystemCommandError.audioUnavailable)
        }
        return toggleMute(
            deviceID: deviceID,
            scope: kAudioDevicePropertyScopeInput,
            unsupportedError: .microphoneMuteUnsupported
        )
    }

    private nonisolated static func toggleMute(
        deviceID: AudioDeviceID,
        scope: AudioObjectPropertyScope,
        unsupportedError: SystemCommandError
    ) -> Result<Bool, Error> {
        let candidateElements: [AudioObjectPropertyElement] = [
            kAudioObjectPropertyElementMain,
            1,
        ]
        for element in candidateElements {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: scope,
                mElement: element
            )
            guard AudioObjectHasProperty(deviceID, &address) else { continue }
            var settable: DarwinBoolean = false
            if AudioObjectIsPropertySettable(deviceID, &address, &settable) == noErr, !settable.boolValue {
                continue
            }
            var muted: UInt32 = 0
            var size = UInt32(MemoryLayout<UInt32>.size)
            guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &muted) == noErr else {
                continue
            }
            var newMuted: UInt32 = muted == 0 ? 1 : 0
            if AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &newMuted) == noErr {
                return .success(newMuted != 0)
            }
        }
        return .failure(unsupportedError)
    }

    private nonisolated static func setMuteState(
        _ muted: Bool,
        deviceID: AudioDeviceID,
        scope: AudioObjectPropertyScope
    ) {
        let candidateElements: [AudioObjectPropertyElement] = [
            kAudioObjectPropertyElementMain,
            1,
        ]
        for element in candidateElements {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: scope,
                mElement: element
            )
            guard AudioObjectHasProperty(deviceID, &address) else { continue }
            var value: UInt32 = muted ? 1 : 0
            let size = UInt32(MemoryLayout<UInt32>.size)
            if AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &value) == noErr {
                return
            }
        }
    }

    private nonisolated static func defaultAudioDeviceID(direction: AudioDirection) -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: direction == .output
                ? kAudioHardwarePropertyDefaultOutputDevice
                : kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        ) == noErr, deviceID != 0 else {
            return nil
        }
        return deviceID
    }

    private nonisolated static func hasAudioStreams(deviceID: AudioDeviceID, scope: AudioObjectPropertyScope) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &dataSize) == noErr else {
            return false
        }
        return dataSize > 0
    }

    private nonisolated static func audioStringProperty(
        deviceID: AudioDeviceID,
        selector: AudioObjectPropertySelector
    ) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var cfStr: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &cfStr) == noErr,
              let value = cfStr?.takeRetainedValue() as String?
        else {
            return nil
        }
        return value
    }

    // MARK: - System Settings Panes

    static func systemSettingsPanes() -> [SystemSettingsPane] {
        SystemSettingsScanner.panes()
    }

    static func icon(for pane: SystemSettingsPane) -> NSImage? {
        SystemSettingsScanner.icon(for: pane)
    }

    static func openSystemSettingsPane(_ pane: SystemSettingsPane) {
        if !pane.isThirdParty,
           let bundleID = pane.bundleID,
           let url = URL(string: "x-apple.systempreferences:\(bundleID)") {
            NSWorkspace.shared.open(url)
            return
        }
        NSWorkspace.shared.open(pane.bundleURL)
    }
}

enum SystemSettingsScanner {
    private nonisolated static let defaultExtensionsDirectory = URL(
        fileURLWithPath: "/System/Library/ExtensionKit/Extensions",
        isDirectory: true
    )
    private nonisolated static let settingsExtensionPoint = "com.apple.Settings.extension.ui"

    private nonisolated static let nameOverrides: [String: String] = [
        "com.apple.Battery-Settings.extension": "Battery"
    ]

    private nonisolated static let iconContentTypeOverrides: [String: String] = [
        "com.apple.Battery-Settings.extension": "com.apple.graphic-icon.battery"
    ]

    private nonisolated static let skippedBundleIDs: Set<String> = [
        "com.apple.FollowUpSettings.FollowUpSettingsExtension",
        "com.apple.HeadphoneSettings"
    ]

    private struct Cache {
        let directoryDates: [Date?]
        let languages: [String]
        let panes: [SystemSettingsPane]
    }

    private static var cache: Cache?
    private static var iconCache: [String: NSImage] = [:]

    static func panes() -> [SystemSettingsPane] {
        let prefPaneDirs = defaultPreferencePaneDirectories()
        let allDirs = [defaultExtensionsDirectory] + prefPaneDirs
        let dates = allDirs.map {
            try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        }
        let languages = Locale.preferredLanguages
        if let cache, cache.directoryDates == dates, cache.languages == languages {
            return cache.panes
        }

        let scanned = scan(
            extensionsDirectory: defaultExtensionsDirectory,
            preferencePaneDirectories: prefPaneDirs
        )
        cache = Cache(directoryDates: dates, languages: languages, panes: scanned)
        return scanned
    }

    static func icon(for pane: SystemSettingsPane) -> NSImage? {
        if pane.symbolName != nil {
            return nil
        }
        if let cached = iconCache[pane.id] {
            return cached
        }
        let image: NSImage
        if let typeID = pane.iconContentTypeIdentifier, let utType = UTType(typeID) {
            image = NSWorkspace.shared.icon(for: utType)
        } else {
            image = NSWorkspace.shared.icon(forFile: pane.bundleURL.path)
        }
        image.size = NSSize(width: 32, height: 32)
        iconCache[pane.id] = image
        return image
    }

    nonisolated static func defaultPreferencePaneDirectories() -> [URL] {
        [
            URL(fileURLWithPath: "/Library/PreferencePanes", isDirectory: true),
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/PreferencePanes", isDirectory: true)
        ]
    }

    nonisolated static func scan(
        extensionsDirectory: URL?,
        preferencePaneDirectories: [URL]
    ) -> [SystemSettingsPane] {
        let fm = FileManager.default
        var panes: [SystemSettingsPane] = []
        var seenIDs: Set<String> = []

        if let extensionsDirectory,
           let items = try? fm.contentsOfDirectory(
               at: extensionsDirectory,
               includingPropertiesForKeys: nil,
               options: [.skipsHiddenFiles]
           ) {
            for url in items where url.pathExtension == "appex" {
                guard let pane = parseSettingsExtension(at: url) else { continue }
                if seenIDs.insert(pane.id).inserted {
                    panes.append(pane)
                }
            }
        }

        for dir in preferencePaneDirectories {
            guard let items = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else { continue }

            for url in items where url.pathExtension == "prefPane" {
                guard let pane = parsePreferencePane(at: url) else { continue }
                if seenIDs.insert(pane.id).inserted {
                    panes.append(pane)
                }
            }
        }

        return panes.sorted {
            $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
        }
    }

    private nonisolated static func parseSettingsExtension(at url: URL) -> SystemSettingsPane? {
        guard let bundle = Bundle(url: url),
              let info = bundle.infoDictionary,
              isSettingsExtension(info: info),
              let bundleID = bundle.bundleIdentifier ?? (info["CFBundleIdentifier"] as? String),
              !bundleID.isEmpty,
              !skippedBundleIDs.contains(bundleID)
        else {
            return nil
        }

        let localized = bundle.localizedInfoDictionary
        let baseName = (info["CFBundleDisplayName"] as? String)
            ?? (info["CFBundleName"] as? String)
            ?? url.deletingPathExtension().lastPathComponent
        let localizedName = (localized?["CFBundleDisplayName"] as? String)
            ?? (localized?["CFBundleName"] as? String)
        let title = nameOverrides[bundleID]
            ?? nonEmpty(localizedName)
            ?? nonEmpty(baseName)
            ?? url.deletingPathExtension().lastPathComponent

        var keywordSet = Set<String>()
        if let english = englishDisplayName(in: bundle) ?? nonEmpty(baseName),
           english.caseInsensitiveCompare(title) != .orderedSame {
            keywordSet.insert(english)
        }
        for normalized in normalizedHyphenVariants(of: title) {
            keywordSet.insert(normalized)
        }

        let settingsAttrs = (info["EXAppExtensionAttributes"] as? [String: Any])?[
            "SettingsExtensionAttributes"
        ] as? [String: Any]
        if let searchTermsName = settingsAttrs?["searchTermsFileName"] as? String {
            for term in loadSearchTerms(named: searchTermsName, in: bundle) {
                keywordSet.insert(term)
            }
        }

        return SystemSettingsPane(
            id: "settings-ext-\(bundleID)",
            title: title,
            subtitle: "System Settings",
            bundleID: bundleID,
            bundleURL: url,
            keywords: Array(keywordSet),
            symbolName: nil,
            iconContentTypeIdentifier: iconContentTypeOverrides[bundleID],
            isThirdParty: false
        )
    }

    private nonisolated static func parsePreferencePane(at url: URL) -> SystemSettingsPane? {
        let bundle = Bundle(url: url)
        let info = bundle?.infoDictionary ?? [:]
        let localized = bundle?.localizedInfoDictionary
        let fallbackName = url.deletingPathExtension().lastPathComponent
        let rawTitle = (localized?["NSPrefPaneIconLabel"] as? String)
            ?? (localized?["CFBundleDisplayName"] as? String)
            ?? (localized?["CFBundleName"] as? String)
            ?? (info["NSPrefPaneIconLabel"] as? String)
            ?? (info["CFBundleDisplayName"] as? String)
            ?? (info["CFBundleName"] as? String)
            ?? fallbackName
        let title = rawTitle
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = title.isEmpty ? fallbackName : title
        let bundleID = bundle?.bundleIdentifier ?? (info["CFBundleIdentifier"] as? String)

        var keywords = Set<String>(normalizedHyphenVariants(of: finalTitle))
        if fallbackName.caseInsensitiveCompare(finalTitle) != .orderedSame {
            keywords.insert(fallbackName)
        }
        keywords.insert("preference pane")

        return SystemSettingsPane(
            id: "prefpane-\(url.path)",
            title: finalTitle,
            subtitle: "Third-Party Preference Pane",
            bundleID: bundleID,
            bundleURL: url,
            keywords: Array(keywords),
            symbolName: nil,
            iconContentTypeIdentifier: nil,
            isThirdParty: true
        )
    }

    private nonisolated static func isSettingsExtension(info: [String: Any]) -> Bool {
        let exAttrs = info["EXAppExtensionAttributes"] as? [String: Any]
        let exPoint = exAttrs?["EXExtensionPointIdentifier"] as? String
        let nsPoint = (info["NSExtension"] as? [String: Any])?["NSExtensionPointIdentifier"] as? String
        guard exPoint == settingsExtensionPoint || nsPoint == settingsExtensionPoint else {
            return false
        }
        if let settingsAttrs = exAttrs?["SettingsExtensionAttributes"] as? [String: Any],
           let allowsURL = settingsAttrs["allowsXAppleSystemPreferencesURLScheme"] as? Bool {
            return allowsURL
        }
        return false
    }

    private nonisolated static func englishDisplayName(in bundle: Bundle) -> String? {
        guard let enURL = bundle.url(forResource: "InfoPlist", withExtension: "strings", subdirectory: nil, localization: "en"),
              let dict = NSDictionary(contentsOf: enURL) as? [String: String]
        else {
            return nil
        }
        return nonEmpty(dict["CFBundleDisplayName"]) ?? nonEmpty(dict["CFBundleName"])
    }

    private nonisolated static func loadSearchTerms(named name: String, in bundle: Bundle) -> [String] {
        let url = bundle.url(forResource: name, withExtension: "searchTerms")
            ?? bundle.url(forResource: name, withExtension: "searchTerms", subdirectory: nil, localization: "en")
        guard let url,
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else {
            return []
        }

        var terms = Set<String>()
        for (_, value) in plist {
            guard let group = value as? [String: Any],
                  let entries = group["localizableStrings"] as? [[String: Any]]
            else { continue }
            for entry in entries {
                if let title = entry["title"] as? String {
                    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        terms.insert(trimmed)
                    }
                }
                if let index = entry["index"] as? String {
                    for part in index.split(separator: ",") {
                        let word = part.trimmingCharacters(in: .whitespacesAndNewlines)
                        if word.count >= 2 {
                            terms.insert(word)
                        }
                    }
                }
            }
        }
        return Array(terms)
    }

    private nonisolated static func normalizedHyphenVariants(of string: String) -> [String] {
        let nonBreakingHyphen = "\u{2011}"
        guard string.contains(nonBreakingHyphen) else { return [] }
        let asciiHyphen = string.replacingOccurrences(of: nonBreakingHyphen, with: "-")
        let noHyphen = string.replacingOccurrences(of: nonBreakingHyphen, with: "")
        return [asciiHyphen, noHyphen]
    }

    private nonisolated static func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty
        else {
            return nil
        }
        return trimmed
    }
}
