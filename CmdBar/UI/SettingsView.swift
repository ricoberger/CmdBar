import SwiftUI

struct SettingsView: View {
    @Bindable var settings: SettingsStore
    let clipboardStore: ClipboardStore
    @State private var sampleString: String = ""
    @State private var accessibilityGranted: Bool = WindowManager.isAccessibilityTrusted()

    var body: some View {
        TabView {
            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }

            randomStringTab
                .tabItem { Label("Random String", systemImage: "key") }

            clipboardTab
                .tabItem { Label("Clipboard", systemImage: "clipboard") }
        }
        .padding(20)
        .frame(width: 480, height: 340)
        .onAppear {
            refreshSample()
            accessibilityGranted = WindowManager.isAccessibilityTrusted()
        }
    }

    private var generalTab: some View {
        Form {
            Section("Launcher Hotkey") {
                LabeledContent("Toggle CmdBar") {
                    HotkeyRecorderView(hotkey: $settings.hotkey)
                }
                Text("Default is ⌘Space. Disable Spotlight's ⌘Space shortcut in System Settings → Keyboard → Keyboard Shortcuts → Spotlight to avoid conflicts.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Permissions") {
                LabeledContent("Accessibility") {
                    HStack(spacing: 8) {
                        Image(systemName: accessibilityGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(accessibilityGranted ? .green : .orange)
                        Text(accessibilityGranted ? "Granted" : "Not Granted")
                        Button("Open Settings") {
                            WindowManager.openAccessibilitySettings()
                        }
                        Button("Recheck") {
                            accessibilityGranted = WindowManager.isAccessibilityTrusted()
                        }
                    }
                }
                Text("Required for window positioning/sizing, window search, and auto-pasting clipboard entries.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var randomStringTab: some View {
        Form {
            Section("Default Format") {
                Stepper(
                    "Default length: \(settings.randomStringOptions.length)",
                    value: $settings.randomStringOptions.length,
                    in: RandomStringGenerator.minLength...RandomStringGenerator.maxLength
                )
                .onChange(of: settings.randomStringOptions) { _, _ in
                    refreshSample()
                }

                Toggle("Lowercase (a–z)", isOn: $settings.randomStringOptions.includeLowercase)
                Toggle("Uppercase (A–Z)", isOn: $settings.randomStringOptions.includeUppercase)
                Toggle("Digits (0–9)", isOn: $settings.randomStringOptions.includeDigits)
                Toggle("Symbols (!@#$…)", isOn: $settings.randomStringOptions.includeSymbols)
                Toggle("Exclude ambiguous characters (0, O, 1, l, I)", isOn: $settings.randomStringOptions.excludeAmbiguous)
            }

            Section("Preview") {
                HStack {
                    Text(sampleString)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button("Regenerate") {
                        refreshSample()
                    }
                }
                Text("Inline commands: `rand`, `rand 32`, `rand 20 symbols`, `uuid`, `hex 16`, `pin 6`.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var clipboardTab: some View {
        Form {
            Section("History") {
                Stepper(
                    "Retention: \(settings.clipboardRetentionDays) days",
                    value: $settings.clipboardRetentionDays,
                    in: 1...365
                )

                Toggle("Auto-paste into previous app on Enter", isOn: $settings.autoPasteOnSelect)

                LabeledContent("Stored entries") {
                    HStack {
                        Text("\(clipboardStore.entries.count)")
                            .foregroundStyle(.secondary)
                        Button("Clear History", role: .destructive) {
                            clipboardStore.clearAll()
                        }
                        .disabled(clipboardStore.entries.isEmpty)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func refreshSample() {
        sampleString = RandomStringGenerator.generate(options: settings.randomStringOptions)
    }
}
