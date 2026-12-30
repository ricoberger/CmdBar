import AppKit
import ApplicationServices
import AudioToolbox
import CoreAudio
import CoreBluetooth
import CoreGraphics
import Darwin
import Foundation
import IOBluetooth
import IOKit
import IOKit.pwr_mgt
import Observation
import UniformTypeIdentifiers
import Vision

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

nonisolated enum BluetoothAccessState: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
}

nonisolated enum BluetoothDeviceType: String, Hashable, Sendable {
    case headphones
    case speaker
    case keyboard
    case mouse
    case trackpad
    case gamepad
    case phone
    case computer
    case generic

    var symbolName: String {
        switch self {
        case .headphones: return "headphones"
        case .speaker: return "hifispeaker"
        case .keyboard: return "keyboard"
        case .mouse: return "computermouse"
        case .trackpad: return "rectangle.and.hand.point.up.left"
        case .gamepad: return "gamecontroller"
        case .phone: return "iphone"
        case .computer: return "laptopcomputer"
        case .generic: return "antenna.radiowaves.left.and.right"
        }
    }

    var displayName: String {
        switch self {
        case .headphones: return "Headphones"
        case .speaker: return "Speaker"
        case .keyboard: return "Keyboard"
        case .mouse: return "Mouse"
        case .trackpad: return "Trackpad"
        case .gamepad: return "Controller"
        case .phone: return "Phone"
        case .computer: return "Computer"
        case .generic: return "Bluetooth Device"
        }
    }
}

nonisolated struct BluetoothDeviceInfo: Identifiable, Hashable, Sendable {
    let address: String
    let name: String
    let isConnected: Bool
    let deviceType: BluetoothDeviceType
    let batteryPercent: Int?

    var id: String { address }

    var subtitle: String {
        var parts: [String] = [isConnected ? "Connected" : "Disconnected"]
        parts.append(deviceType.displayName)
        if let batteryPercent {
            parts.append("\(batteryPercent)%")
        }
        return parts.joined(separator: " · ")
    }
}

nonisolated struct KeepAwakePreset: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let duration: TimeInterval?

    static let defaults: [KeepAwakePreset] = [
        KeepAwakePreset(id: "indefinite", title: "Indefinitely", duration: nil),
        KeepAwakePreset(id: "15m", title: "15 Minutes", duration: 15 * 60),
        KeepAwakePreset(id: "30m", title: "30 Minutes", duration: 30 * 60),
        KeepAwakePreset(id: "1h", title: "1 Hour", duration: 60 * 60),
        KeepAwakePreset(id: "2h", title: "2 Hours", duration: 2 * 60 * 60),
        KeepAwakePreset(id: "4h", title: "4 Hours", duration: 4 * 60 * 60),
        KeepAwakePreset(id: "8h", title: "8 Hours", duration: 8 * 60 * 60),
    ]
}

@Observable
final class KeepAwakeManager {
    typealias AssertionCreator = (_ allowDisplaySleep: Bool) -> IOPMAssertionID?
    typealias AssertionReleaser = (_ assertionID: IOPMAssertionID) -> Void

    private(set) var isActive: Bool = false
    private(set) var endDate: Date?
    private(set) var remainingSeconds: TimeInterval?
    private(set) var allowsDisplaySleep: Bool = false

    var onChange: (() -> Void)?

    private var assertionID: IOPMAssertionID?
    private var tickTimer: Timer?
    private var sleepObserver: NSObjectProtocol?
    private let createAssertion: AssertionCreator
    private let releaseAssertion: AssertionReleaser

    init(
        observeWorkspaceSleep: Bool = true,
        createAssertion: @escaping AssertionCreator = KeepAwakeManager.defaultCreateAssertion,
        releaseAssertion: @escaping AssertionReleaser = KeepAwakeManager.defaultReleaseAssertion
    ) {
        self.createAssertion = createAssertion
        self.releaseAssertion = releaseAssertion

        if observeWorkspaceSleep {
            self.sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.willSleepNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.stop()
                }
            }
        }
    }

    deinit {
        if let sleepObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver)
        }
        tickTimer?.invalidate()
        if let assertionID {
            releaseAssertion(assertionID)
        }
    }

    var formattedRemaining: String? {
        guard let remainingSeconds else { return nil }
        return TimerDraft.formatDuration(max(0, remainingSeconds))
    }

    var displayTitle: String {
        if let formattedRemaining {
            return "Keep Awake — \(formattedRemaining) remaining"
        }
        return "Keep Awake — Indefinitely"
    }

    var displaySubtitle: String {
        allowsDisplaySleep
            ? "Preventing system sleep (display may sleep)"
            : "Preventing display and system sleep"
    }

    @discardableResult
    func start(duration: TimeInterval?, allowDisplaySleep: Bool, now: Date = Date()) -> Bool {
        if let existing = assertionID {
            releaseAssertion(existing)
            assertionID = nil
        }

        guard let newID = createAssertion(allowDisplaySleep) else {
            isActive = false
            endDate = nil
            remainingSeconds = nil
            stopTickTimer()
            onChange?()
            return false
        }

        assertionID = newID
        allowsDisplaySleep = allowDisplaySleep
        isActive = true

        if let duration, duration > 0 {
            endDate = now.addingTimeInterval(duration)
            remainingSeconds = duration
            startTickTimer()
        } else {
            endDate = nil
            remainingSeconds = nil
            stopTickTimer()
        }

        onChange?()
        return true
    }

    func extend(by additionalSeconds: TimeInterval?, now: Date = Date()) {
        guard isActive else { return }

        if let additionalSeconds, additionalSeconds > 0 {
            let baseDate: Date
            if let endDate, endDate > now {
                baseDate = endDate
            } else {
                baseDate = now
            }
            let nextEnd = baseDate.addingTimeInterval(additionalSeconds)
            endDate = nextEnd
            remainingSeconds = max(0, nextEnd.timeIntervalSince(now))
            startTickTimer()
        } else {
            endDate = nil
            remainingSeconds = nil
            stopTickTimer()
        }

        onChange?()
    }

    func updateDisplaySleepPolicy(allowDisplaySleep: Bool, now: Date = Date()) {
        guard isActive, allowsDisplaySleep != allowDisplaySleep else { return }
        let remaining: TimeInterval? = endDate.map { max(1, $0.timeIntervalSince(now)) }
        _ = start(duration: remaining, allowDisplaySleep: allowDisplaySleep, now: now)
    }

    func stop() {
        let wasActive = isActive || assertionID != nil
        if let assertionID {
            releaseAssertion(assertionID)
            self.assertionID = nil
        }
        stopTickTimer()
        isActive = false
        endDate = nil
        remainingSeconds = nil
        if wasActive {
            onChange?()
        }
    }

    func tick(now: Date = Date()) {
        guard isActive, let endDate else {
            stopTickTimer()
            return
        }
        let remaining = endDate.timeIntervalSince(now)
        if remaining <= 0 {
            stop()
            return
        }
        remainingSeconds = remaining
        onChange?()
    }

    private func startTickTimer() {
        guard tickTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func stopTickTimer() {
        tickTimer?.invalidate()
        tickTimer = nil
    }

    nonisolated static func defaultCreateAssertion(allowDisplaySleep: Bool) -> IOPMAssertionID? {
        let assertionType: CFString = allowDisplaySleep
            ? (kIOPMAssertionTypeNoIdleSleep as CFString)
            : (kIOPMAssertionTypeNoDisplaySleep as CFString)
        let reason = "CmdBar Keep Awake" as CFString
        var assertionID: IOPMAssertionID = 0
        let status = IOPMAssertionCreateWithName(
            assertionType,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason,
            &assertionID
        )
        return status == kIOReturnSuccess ? assertionID : nil
    }

    nonisolated static func defaultReleaseAssertion(_ assertionID: IOPMAssertionID) {
        IOPMAssertionRelease(assertionID)
    }
}

nonisolated enum ProcessSortOrder: String, CaseIterable, Identifiable, Hashable, Sendable {
    case memory
    case cpu
    case name

    var id: String { rawValue }

    var title: String {
        switch self {
        case .memory: return "Memory"
        case .cpu: return "CPU"
        case .name: return "Name"
        }
    }
}

nonisolated struct SystemProcessItem: Identifiable, Hashable, Sendable {
    let pid: Int32
    let name: String
    let commandPath: String
    let memoryBytes: UInt64
    let cpuPercent: Double
    let isApplication: Bool

    var id: Int32 { pid }

    var formattedMemory: String {
        let mb = Double(memoryBytes) / (1024.0 * 1024.0)
        if mb >= 1024.0 {
            return String(format: "%.2f GB", mb / 1024.0)
        }
        if mb >= 1.0 {
            return "\(Int(mb.rounded())) MB"
        }
        let kb = max(1, memoryBytes / 1024)
        return "\(kb) KB"
    }

    var formattedCPU: String {
        String(format: "%.1f%%", max(0, cpuPercent))
    }

    var subtitle: String {
        "PID \(pid) · \(formattedMemory) · \(formattedCPU)"
    }
}

nonisolated struct RecognizedTextBlock: Equatable, Sendable {
    let text: String
    /// Vision normalized bounding box (origin bottom-left, 0...1).
    let minX: Double
    let minY: Double
    let maxY: Double

    var midY: Double { (minY + maxY) / 2.0 }
    var height: Double { max(0.001, maxY - minY) }
}

nonisolated enum SystemSubcommand: String, CaseIterable, Identifiable, Hashable, Sendable {
    case audioInput
    case audioOutput
    case bluetoothDevices
    case dismissNotifications
    case ejectAllDisks
    case emptyTrash
    case extractText
    case hideOtherApps
    case keepAwake
    case lockScreen
    case logOut
    case nextTrack
    case openTrash
    case playPause
    case previousTrack
    case processes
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
        case .bluetoothDevices: return "Bluetooth Devices"
        case .dismissNotifications: return "Dismiss Notifications"
        case .ejectAllDisks: return "Eject All Disks"
        case .emptyTrash: return "Empty Trash"
        case .extractText: return "Extract Text"
        case .hideOtherApps: return "Hide All Apps Except Frontmost"
        case .keepAwake: return "Keep Awake"
        case .lockScreen: return "Lock Screen"
        case .logOut: return "Log Out"
        case .nextTrack: return "Next Track"
        case .openTrash: return "Open Trash"
        case .playPause: return "Play / Pause"
        case .previousTrack: return "Previous Track"
        case .processes: return "Processes"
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
        case .bluetoothDevices: return "Connect or disconnect paired Bluetooth devices"
        case .dismissNotifications: return "Clear visible Notification Center banners"
        case .ejectAllDisks: return "Eject all removable disks and volumes"
        case .emptyTrash: return "Permanently empty the Trash"
        case .extractText: return "Extract text from a screen region or image using OCR"
        case .hideOtherApps: return "Hide all running apps except the frontmost one"
        case .keepAwake: return "Prevent your Mac from sleeping"
        case .lockScreen: return "Lock your Mac immediately"
        case .logOut: return "Log out of the current macOS session"
        case .nextTrack: return "Skip to the next media track"
        case .openTrash: return "Open the Trash folder in Finder"
        case .playPause: return "Play or pause current media playback"
        case .previousTrack: return "Return to the previous media track"
        case .processes: return "Inspect running processes and quit or force quit them"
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
        case .bluetoothDevices: return "headphones"
        case .dismissNotifications: return "bell.slash"
        case .ejectAllDisks: return "eject"
        case .emptyTrash: return "trash"
        case .extractText: return "text.viewfinder"
        case .hideOtherApps: return "eye.slash"
        case .keepAwake: return "cup.and.saucer"
        case .lockScreen: return "lock"
        case .logOut: return "rectangle.portrait.and.arrow.right"
        case .nextTrack: return "forward"
        case .openTrash: return "trash"
        case .playPause: return "playpause"
        case .previousTrack: return "backward"
        case .processes: return "cpu"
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
        case .bluetoothDevices: return ["bluetooth", "devices", "airpods", "headphones", "connect", "disconnect", "wireless", "bt"]
        case .dismissNotifications: return ["dismiss", "clear", "notifications", "banners", "alerts"]
        case .ejectAllDisks: return ["eject", "unmount", "disk", "drive", "usb", "volume"]
        case .emptyTrash: return ["empty", "trash", "bin", "garbage"]
        case .extractText: return ["ocr", "extract", "text", "screen", "capture", "screenshot", "scan", "vision", "image", "copy"]
        case .hideOtherApps: return ["hide", "apps", "other", "frontmost", "focus", "clean"]
        case .keepAwake: return ["keep", "awake", "caffeinate", "caffeine", "amphetamine", "sleep", "prevent", "screen", "display"]
        case .lockScreen: return ["lock", "screen", "security"]
        case .logOut: return ["logout", "log out", "sign out"]
        case .nextTrack: return ["next", "track", "skip", "song", "media", "music"]
        case .openTrash: return ["trash", "bin", "garbage", "deleted"]
        case .playPause: return ["play", "pause", "media", "music", "audio", "toggle"]
        case .previousTrack: return ["previous", "prev", "back", "track", "song", "media", "music"]
        case .processes: return ["processes", "activity", "monitor", "kill", "force quit", "quit", "pid", "cpu", "memory", "ram", "top"]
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
        audioDirection != nil
            || self == .setVolume
            || self == .settings
            || self == .bluetoothDevices
            || self == .keepAwake
            || self == .processes
            || self == .extractText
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
    case bluetoothConnectionFailed(String)
    case processTerminationFailed(String)
    case ocrFailed(String)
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
        case .bluetoothConnectionFailed(let message):
            return message
        case .processTerminationFailed(let message):
            return message
        case .ocrFailed(let message):
            return message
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
        case .audioInput, .audioOutput, .bluetoothDevices, .extractText, .keepAwake, .processes, .settings, .setVolume:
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

    static func currentBluetoothAccessState() -> BluetoothAccessState {
        switch CBManager.authorization {
        case .allowedAlways:
            return .authorized
        case .denied, .restricted:
            return .denied
        case .notDetermined:
            return .notDetermined
        @unknown default:
            return .notDetermined
        }
    }

    static func openBluetoothPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth") {
            NSWorkspace.shared.open(url)
        }
    }

    static func requestBluetoothAccess() {
        _ = IOBluetoothDevice.pairedDevices()
    }

    static func isBluetoothPoweredOn() -> Bool? {
        typealias GetPowerStateFunc = @convention(c) () -> Int32
        let path = "/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth"
        guard let handle = dlopen(path, RTLD_LAZY) else { return nil }
        defer { dlclose(handle) }
        guard let getSym = dlsym(handle, "IOBluetoothPreferenceGetControllerPowerState") else { return nil }
        let getState = unsafeBitCast(getSym, to: GetPowerStateFunc.self)
        return getState() != 0
    }

    static func setBluetoothPower(_ enabled: Bool) -> Result<Bool, Error> {
        typealias SetPowerStateFunc = @convention(c) (Int32) -> Void
        let path = "/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth"
        guard let handle = dlopen(path, RTLD_LAZY) else {
            return .failure(SystemCommandError.bluetoothUnavailable)
        }
        defer { dlclose(handle) }

        guard let setSym = dlsym(handle, "IOBluetoothPreferenceSetControllerPowerState") else {
            return .failure(SystemCommandError.bluetoothUnavailable)
        }

        let setState = unsafeBitCast(setSym, to: SetPowerStateFunc.self)
        setState(enabled ? 1 : 0)
        return .success(enabled)
    }

    private static func toggleBluetooth() -> Result<Bool, Error> {
        guard let current = isBluetoothPoweredOn() else {
            return .failure(SystemCommandError.bluetoothUnavailable)
        }
        return setBluetoothPower(!current)
    }

    // MARK: - Bluetooth Devices

    nonisolated static func pairedBluetoothDevices() -> [BluetoothDeviceInfo] {
        guard let rawDevices = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else {
            return []
        }

        let batteryLookup = bluetoothBatteryPercentages()
        var devices: [BluetoothDeviceInfo] = []
        devices.reserveCapacity(rawDevices.count)

        for device in rawDevices {
            guard let address = device.addressString?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !address.isEmpty
            else {
                continue
            }
            let trimmedName = device.nameOrAddress?.trimmingCharacters(in: .whitespacesAndNewlines)
            let name = (trimmedName?.isEmpty == false ? trimmedName : nil) ?? address
            let normalizedAddress = normalizeBluetoothAddress(address)
            let deviceType = classifyBluetoothDevice(
                majorClass: device.deviceClassMajor,
                minorClass: device.deviceClassMinor,
                name: name
            )
            let battery = batteryLookup.byAddress[normalizedAddress]
                ?? batteryLookup.byName[name.lowercased()]

            devices.append(
                BluetoothDeviceInfo(
                    address: address,
                    name: name,
                    isConnected: device.isConnected(),
                    deviceType: deviceType,
                    batteryPercent: battery
                )
            )
        }

        return sortBluetoothDevices(devices)
    }

    nonisolated static func setBluetoothDeviceConnected(
        address: String,
        connect: Bool
    ) -> Result<Bool, Error> {
        guard let device = IOBluetoothDevice(addressString: address) else {
            return .failure(SystemCommandError.bluetoothConnectionFailed("Bluetooth device could not be found."))
        }
        let trimmedName = device.nameOrAddress?.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = (trimmedName?.isEmpty == false ? trimmedName : nil) ?? address
        let status: IOReturn = connect ? device.openConnection() : device.closeConnection()
        if status == kIOReturnSuccess {
            return .success(connect)
        }
        let verb = connect ? "connect to" : "disconnect from"
        return .failure(SystemCommandError.bluetoothConnectionFailed("Failed to \(verb) \(name)."))
    }

    nonisolated static func sortBluetoothDevices(_ devices: [BluetoothDeviceInfo]) -> [BluetoothDeviceInfo] {
        devices.sorted { lhs, rhs in
            if lhs.isConnected != rhs.isConnected {
                return lhs.isConnected && !rhs.isConnected
            }
            let nameOrder = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
            if nameOrder != .orderedSame {
                return nameOrder == .orderedAscending
            }
            return lhs.address < rhs.address
        }
    }

    nonisolated static func normalizeBluetoothAddress(_ address: String) -> String {
        address
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: ":", with: "-")
    }

    nonisolated static func classifyBluetoothDevice(
        majorClass: BluetoothDeviceClassMajor,
        minorClass: BluetoothDeviceClassMinor,
        name: String
    ) -> BluetoothDeviceType {
        let lower = name.lowercased()

        // Name hints take precedence for common Apple / Bluetooth peripherals whose minor class is generic.
        if lower.contains("trackpad") {
            return .trackpad
        }
        if lower.contains("keyboard") {
            return .keyboard
        }
        if lower.contains("mouse") {
            return .mouse
        }
        if lower.contains("airpods") || lower.contains("headphone") || lower.contains("buds")
            || lower.contains("beats") || lower.contains("earbud") || lower.contains("headset") {
            return .headphones
        }
        if lower.contains("speaker") || lower.contains("homepod") || lower.contains("soundbar") {
            return .speaker
        }
        if lower.contains("controller") || lower.contains("gamepad") || lower.contains("dualsense")
            || lower.contains("dualshock") || lower.contains("xbox") || lower.contains("joy-con") {
            return .gamepad
        }

        switch majorClass {
        case UInt32(kBluetoothDeviceClassMajorAudio):
            switch minorClass {
            case UInt32(kBluetoothDeviceClassMinorAudioLoudspeaker),
                 UInt32(kBluetoothDeviceClassMinorAudioHiFi):
                return .speaker
            default:
                return .headphones
            }
        case UInt32(kBluetoothDeviceClassMajorPeripheral):
            let minorMasked = minorClass & 0x30
            if minorMasked == UInt32(kBluetoothDeviceClassMinorPeripheral1Keyboard) {
                return .keyboard
            }
            if minorMasked == UInt32(kBluetoothDeviceClassMinorPeripheral1Pointing) {
                return .mouse
            }
            let subType = minorClass & 0x0F
            if subType == UInt32(kBluetoothDeviceClassMinorPeripheral2Joystick)
                || subType == UInt32(kBluetoothDeviceClassMinorPeripheral2Gamepad) {
                return .gamepad
            }
            return .generic
        case UInt32(kBluetoothDeviceClassMajorPhone):
            return .phone
        case UInt32(kBluetoothDeviceClassMajorComputer):
            return .computer
        default:
            return .generic
        }
    }

    private nonisolated struct BluetoothBatteryLookup {
        var byAddress: [String: Int] = [:]
        var byName: [String: Int] = [:]
    }

    private nonisolated static func bluetoothBatteryPercentages() -> BluetoothBatteryLookup {
        var lookup = BluetoothBatteryLookup()
        let serviceNames = [
            "AppleDeviceManagementHIDEventService",
            "AppleBluetoothHIDKeyboard",
            "BNBMouseDevice",
            "BNBTrackpadDevice",
        ]

        for serviceName in serviceNames {
            guard let matching = IOServiceMatching(serviceName) else { continue }
            var iterator: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
                continue
            }
            defer { IOObjectRelease(iterator) }

            var service = IOIteratorNext(iterator)
            while service != 0 {
                defer {
                    IOObjectRelease(service)
                    service = IOIteratorNext(iterator)
                }

                var propsRef: Unmanaged<CFMutableDictionary>?
                guard IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                      let props = propsRef?.takeRetainedValue() as? [String: Any]
                else {
                    continue
                }

                guard let rawBattery = props["BatteryPercent"] as? Int,
                      (0...100).contains(rawBattery)
                else {
                    continue
                }

                if let address = props["DeviceAddress"] as? String, !address.isEmpty {
                    lookup.byAddress[normalizeBluetoothAddress(address)] = rawBattery
                }
                if let product = props["Product"] as? String, !product.isEmpty {
                    lookup.byName[product.lowercased()] = rawBattery
                }
            }
        }

        return lookup
    }

    // MARK: - Processes

    static func runningApplicationMetadata() -> (namesByPID: [Int32: String], iconsByPID: [Int32: NSImage]) {
        var names: [Int32: String] = [:]
        var icons: [Int32: NSImage] = [:]
        for app in NSWorkspace.shared.runningApplications {
            let pid = app.processIdentifier
            guard pid > 0 else { continue }
            if let name = app.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
                names[pid] = name
            }
            if let icon = app.icon {
                icons[pid] = icon
            }
        }
        return (names, icons)
    }

    nonisolated static func fetchUserProcesses(
        targetUID: uid_t = getuid(),
        excludingPID: Int32 = getpid(),
        appNamesByPID: [Int32: String] = [:]
    ) -> [SystemProcessItem] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        process.arguments = ["-axo", "pid=,uid=,rss=,pcpu=,comm="]

        let stdout = Pipe()
        process.standardOutput = stdout
        process.standardError = Pipe()

        do {
            try process.run()
        } catch {
            return []
        }

        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard let output = String(data: data, encoding: .utf8) else { return [] }
        return parseProcessSnapshot(
            output,
            targetUID: targetUID,
            excludingPID: excludingPID,
            appNamesByPID: appNamesByPID
        )
    }

    nonisolated static func parseProcessSnapshot(
        _ output: String,
        targetUID: uid_t,
        excludingPID: Int32,
        appNamesByPID: [Int32: String] = [:]
    ) -> [SystemProcessItem] {
        var items: [SystemProcessItem] = []

        for rawLine in output.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }

            // Parse the first 4 whitespace-separated columns (pid, uid, rss, pcpu),
            // leaving the remainder intact so executable paths with spaces are preserved.
            let parts = line.split(maxSplits: 4, omittingEmptySubsequences: true, whereSeparator: \.isWhitespace)
            guard parts.count == 5,
                  let pid = Int32(parts[0]),
                  let uid = uid_t(parts[1]),
                  let rssKiB = UInt64(parts[2]),
                  let cpu = Double(parts[3].replacingOccurrences(of: ",", with: "."))
            else {
                continue
            }

            guard pid > 1, pid != excludingPID, uid == targetUID else { continue }

            let commandPath = String(parts[4]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !commandPath.isEmpty else { continue }

            let fallbackName = URL(fileURLWithPath: commandPath).lastPathComponent
            let appName = appNamesByPID[pid]
            let displayName = (appName?.isEmpty == false ? appName : nil) ?? (fallbackName.isEmpty ? commandPath : fallbackName)

            items.append(
                SystemProcessItem(
                    pid: pid,
                    name: displayName,
                    commandPath: commandPath,
                    memoryBytes: rssKiB * 1024,
                    cpuPercent: max(0, cpu),
                    isApplication: appName != nil
                )
            )
        }

        return items
    }

    nonisolated static func sortProcesses(
        _ processes: [SystemProcessItem],
        by order: ProcessSortOrder
    ) -> [SystemProcessItem] {
        processes.sorted { lhs, rhs in
            switch order {
            case .memory:
                if lhs.memoryBytes != rhs.memoryBytes {
                    return lhs.memoryBytes > rhs.memoryBytes
                }
                if lhs.cpuPercent != rhs.cpuPercent {
                    return lhs.cpuPercent > rhs.cpuPercent
                }
                let nameOrder = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
                if nameOrder != .orderedSame {
                    return nameOrder == .orderedAscending
                }
                return lhs.pid < rhs.pid

            case .cpu:
                if lhs.cpuPercent != rhs.cpuPercent {
                    return lhs.cpuPercent > rhs.cpuPercent
                }
                if lhs.memoryBytes != rhs.memoryBytes {
                    return lhs.memoryBytes > rhs.memoryBytes
                }
                let nameOrder = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
                if nameOrder != .orderedSame {
                    return nameOrder == .orderedAscending
                }
                return lhs.pid < rhs.pid

            case .name:
                let nameOrder = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
                if nameOrder != .orderedSame {
                    return nameOrder == .orderedAscending
                }
                if lhs.memoryBytes != rhs.memoryBytes {
                    return lhs.memoryBytes > rhs.memoryBytes
                }
                return lhs.pid < rhs.pid
            }
        }
    }

    static func terminateProcess(pid: Int32, name: String, force: Bool) -> Result<Void, Error> {
        if let app = NSRunningApplication(processIdentifier: pid) {
            let sent = force ? app.forceTerminate() : app.terminate()
            if sent {
                return .success(())
            }
            if !force {
                return .failure(SystemCommandError.processTerminationFailed("Could not quit \(name)."))
            }
        }

        let signal: Int32 = force ? SIGKILL : SIGTERM
        if Darwin.kill(pid, signal) == 0 || errno == ESRCH {
            return .success(())
        }
        let verb = force ? "force quit" : "quit"
        return .failure(SystemCommandError.processTerminationFailed("Could not \(verb) \(name)."))
    }

    // MARK: - Extract Text (OCR)

    nonisolated static func captureInteractiveScreenImage() -> URL? {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-ocr-\(UUID().uuidString).png")

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-i", "-x", tempURL.path]

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            return nil
        }

        guard process.terminationStatus == 0,
              FileManager.default.fileExists(atPath: tempURL.path),
              let attrs = try? FileManager.default.attributesOfItem(atPath: tempURL.path),
              let size = attrs[.size] as? NSNumber,
              size.intValue > 0
        else {
            try? FileManager.default.removeItem(at: tempURL)
            return nil
        }

        return tempURL
    }

    nonisolated static func extractText(fromImageURL url: URL) -> Result<String, Error> {
        guard let image = NSImage(contentsOf: url),
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else {
            return .failure(SystemCommandError.ocrFailed("Could not read image file."))
        }
        return extractText(from: cgImage)
    }

    nonisolated static func extractText(from cgImage: CGImage) -> Result<String, Error> {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return .failure(SystemCommandError.ocrFailed("Text recognition failed: \(error.localizedDescription)"))
        }

        let observations = request.results ?? []
        let blocks: [RecognizedTextBlock] = observations.compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let trimmed = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            let box = observation.boundingBox
            return RecognizedTextBlock(
                text: trimmed,
                minX: Double(box.minX),
                minY: Double(box.minY),
                maxY: Double(box.maxY)
            )
        }

        return .success(assembleRecognizedText(blocks))
    }

    nonisolated static func assembleRecognizedText(_ blocks: [RecognizedTextBlock]) -> String {
        let valid = blocks.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !valid.isEmpty else { return "" }

        // Sort top-to-bottom (Vision origin is bottom-left, so higher midY is higher on screen).
        let sorted = valid.sorted { lhs, rhs in
            if abs(lhs.midY - rhs.midY) > 0.0001 {
                return lhs.midY > rhs.midY
            }
            return lhs.minX < rhs.minX
        }

        struct LineGroup {
            var blocks: [RecognizedTextBlock]
            var avgMidY: Double
            var maxHeight: Double
        }

        var lines: [LineGroup] = []
        for block in sorted {
            if let lastIndex = lines.indices.last {
                let tolerance = max(lines[lastIndex].maxHeight, block.height) * 0.5
                if abs(block.midY - lines[lastIndex].avgMidY) <= tolerance {
                    lines[lastIndex].blocks.append(block)
                    let count = Double(lines[lastIndex].blocks.count)
                    lines[lastIndex].avgMidY = ((lines[lastIndex].avgMidY * (count - 1)) + block.midY) / count
                    lines[lastIndex].maxHeight = max(lines[lastIndex].maxHeight, block.height)
                    continue
                }
            }
            lines.append(LineGroup(blocks: [block], avgMidY: block.midY, maxHeight: block.height))
        }

        return lines
            .map { line in
                line.blocks
                    .sorted { $0.minX < $1.minX }
                    .map(\.text)
                    .joined(separator: " ")
            }
            .joined(separator: "\n")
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
