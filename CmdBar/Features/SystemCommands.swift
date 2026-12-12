import AppKit
import CoreAudio
import Darwin
import Foundation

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

nonisolated struct SystemConfirmationPrompt: Equatable, Sendable {
    let title: String
    let message: String
    let confirmButton: String
}

nonisolated enum SystemSubcommand: String, CaseIterable, Identifiable, Hashable, Sendable {
    case audioInput
    case audioOutput
    case ejectAllDisks
    case emptyTrash
    case lockScreen
    case logOut
    case restart
    case shutDown
    case sleep
    case startScreenSaver
    case toggleDarkMode
    case toggleMute

    var id: String { rawValue }

    var title: String {
        switch self {
        case .audioInput: return "System: Audio Input"
        case .audioOutput: return "System: Audio Output"
        case .ejectAllDisks: return "System: Eject All Disks"
        case .emptyTrash: return "System: Empty Trash"
        case .lockScreen: return "System: Lock Screen"
        case .logOut: return "System: Log Out"
        case .restart: return "System: Restart"
        case .shutDown: return "System: Shut Down"
        case .sleep: return "System: Sleep"
        case .startScreenSaver: return "System: Start Screen Saver"
        case .toggleDarkMode: return "System: Toggle Dark Mode"
        case .toggleMute: return "System: Toggle Mute"
        }
    }

    var shortTitle: String {
        switch self {
        case .audioInput: return "Audio Input"
        case .audioOutput: return "Audio Output"
        case .ejectAllDisks: return "Eject All Disks"
        case .emptyTrash: return "Empty Trash"
        case .lockScreen: return "Lock Screen"
        case .logOut: return "Log Out"
        case .restart: return "Restart"
        case .shutDown: return "Shut Down"
        case .sleep: return "Sleep"
        case .startScreenSaver: return "Start Screen Saver"
        case .toggleDarkMode: return "Toggle Dark Mode"
        case .toggleMute: return "Toggle Mute"
        }
    }

    var subtitle: String {
        switch self {
        case .audioInput: return "Switch default audio input device"
        case .audioOutput: return "Switch default audio output device"
        case .ejectAllDisks: return "Eject all removable disks and volumes"
        case .emptyTrash: return "Permanently empty the Trash"
        case .lockScreen: return "Lock your Mac immediately"
        case .logOut: return "Log out of the current macOS session"
        case .restart: return "Restart your Mac"
        case .shutDown: return "Shut down your Mac"
        case .sleep: return "Put your Mac to sleep"
        case .startScreenSaver: return "Activate the macOS screen saver"
        case .toggleDarkMode: return "Switch between Light and Dark appearance"
        case .toggleMute: return "Mute or unmute default audio output"
        }
    }

    var systemImage: String {
        switch self {
        case .audioInput: return "mic"
        case .audioOutput: return "speaker.wave.2"
        case .ejectAllDisks: return "eject"
        case .emptyTrash: return "trash"
        case .lockScreen: return "lock"
        case .logOut: return "rectangle.portrait.and.arrow.right"
        case .restart: return "arrow.clockwise"
        case .shutDown: return "power"
        case .sleep: return "moon"
        case .startScreenSaver: return "sparkles.tv"
        case .toggleDarkMode: return "circle.lefthalf.filled"
        case .toggleMute: return "speaker.slash"
        }
    }

    var keywords: [String] {
        switch self {
        case .audioInput: return ["audio", "input", "microphone", "mic", "sound"]
        case .audioOutput: return ["audio", "output", "speaker", "headphones", "airpods", "sound"]
        case .ejectAllDisks: return ["eject", "unmount", "disk", "drive", "usb", "volume"]
        case .emptyTrash: return ["empty", "trash", "bin", "garbage"]
        case .lockScreen: return ["lock", "screen", "security"]
        case .logOut: return ["logout", "log out", "sign out"]
        case .restart: return ["restart", "reboot"]
        case .shutDown: return ["shutdown", "shut down", "power off"]
        case .sleep: return ["sleep", "suspend", "standby"]
        case .startScreenSaver: return ["screensaver", "screen saver"]
        case .toggleDarkMode: return ["dark", "light", "appearance", "theme", "mode"]
        case .toggleMute: return ["mute", "unmute", "audio", "sound", "volume", "silent"]
        }
    }

    var audioDirection: AudioDirection? {
        switch self {
        case .audioOutput: return .output
        case .audioInput: return .input
        default: return nil
        }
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

    var errorDescription: String? {
        switch self {
        case .scriptFailed(let message):
            return message
        case .audioUnavailable:
            return "Could not access the default audio device."
        }
    }
}

enum SystemCommands {
    /// Runs an immediate system command, showing a native confirmation alert first if required.
    /// Returns `nil` if the user cancelled the confirmation dialog, or a status message on completion.
    static func execute(_ command: SystemSubcommand) -> Result<String?, Error> {
        if let prompt = command.confirmationPrompt {
            guard confirm(prompt) else {
                return .success(nil)
            }
        }

        switch command {
        case .audioInput, .audioOutput:
            return .success(nil)

        case .lockScreen:
            lockScreen()
            return .success("Locked screen")

        case .sleep:
            runTool("/usr/bin/pmset", arguments: ["sleepnow"])
            return .success("Putting Mac to sleep")

        case .startScreenSaver:
            let url = URL(fileURLWithPath: "/System/Library/CoreServices/ScreenSaverEngine.app")
            NSWorkspace.shared.open(url)
            return .success("Started screen saver")

        case .toggleDarkMode:
            return runAppleScript(
                #"tell application "System Events" to tell appearance preferences to set dark mode to not dark mode"#
            ).map { _ in "Toggled Dark Mode" }

        case .toggleMute:
            return toggleMute().map { muted in
                muted ? "Muted audio" : "Unmuted audio"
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

    nonisolated static func toggleMute() -> Result<Bool, Error> {
        guard let deviceID = defaultAudioDeviceID(direction: .output) else {
            return .failure(SystemCommandError.audioUnavailable)
        }

        let candidateElements: [AudioObjectPropertyElement] = [
            kAudioObjectPropertyElementMain,
            1,
        ]
        for element in candidateElements {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            guard AudioObjectHasProperty(deviceID, &address) else { continue }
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
        return .failure(SystemCommandError.audioUnavailable)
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
}
