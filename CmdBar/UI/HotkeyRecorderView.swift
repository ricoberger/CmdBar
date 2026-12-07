import AppKit
import Carbon.HIToolbox
import SwiftUI

struct HotkeyRecorderView: View {
    @Binding var hotkey: HotkeyCombo
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 8) {
            Button {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            } label: {
                Text(isRecording ? "Press shortcut…" : hotkey.displayString)
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .frame(minWidth: 120)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
            }
            .buttonStyle(.bordered)
            .tint(isRecording ? .accentColor : nil)

            if hotkey != .defaultHotkey {
                Button("Reset") {
                    stopRecording()
                    hotkey = .defaultHotkey
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            }
        }
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                stopRecording()
                return nil
            }

            let carbonMods = HotkeyRecorderHelpers.carbonModifiers(from: event.modifierFlags)
            guard carbonMods != 0 else { return nil }

            hotkey = HotkeyCombo(keyCode: UInt32(event.keyCode), modifiers: carbonMods)
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}

struct OptionalHotkeyRecorderView: View {
    @Binding var hotkey: HotkeyCombo?
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 8) {
            Button {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            } label: {
                Text(buttonLabel)
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundStyle(hotkey == nil && !isRecording ? .secondary : .primary)
                    .frame(minWidth: 120)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
            }
            .buttonStyle(.bordered)
            .tint(isRecording ? .accentColor : nil)

            if hotkey != nil {
                Button("Clear") {
                    stopRecording()
                    hotkey = nil
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            }
        }
        .onDisappear {
            stopRecording()
        }
    }

    private var buttonLabel: String {
        if isRecording { return "Press shortcut…" }
        return hotkey?.displayString ?? "Record Shortcut"
    }

    private func startRecording() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                stopRecording()
                return nil
            }

            let carbonMods = HotkeyRecorderHelpers.carbonModifiers(from: event.modifierFlags)
            guard carbonMods != 0 else { return nil }

            hotkey = HotkeyCombo(keyCode: UInt32(event.keyCode), modifiers: carbonMods)
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}

private enum HotkeyRecorderHelpers {
    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var result: UInt32 = 0
        if flags.contains(.command) { result |= UInt32(cmdKey) }
        if flags.contains(.option) { result |= UInt32(optionKey) }
        if flags.contains(.control) { result |= UInt32(controlKey) }
        if flags.contains(.shift) { result |= UInt32(shiftKey) }
        return result
    }
}
