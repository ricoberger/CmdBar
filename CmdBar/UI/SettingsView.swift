import AppKit
import SwiftUI

private enum SettingsSection: String, CaseIterable, Identifiable {
    case general
    case appLauncher
    case randomString
    case clipboard

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .appLauncher: return "Apps"
        case .randomString: return "Generator"
        case .clipboard: return "Clipboard"
        }
    }

    var symbolName: String {
        switch self {
        case .general: return "gearshape.fill"
        case .appLauncher: return "square.grid.2x2.fill"
        case .randomString: return "key.fill"
        case .clipboard: return "clipboard.fill"
        }
    }

    var badgeColor: Color {
        switch self {
        case .general: return .gray
        case .appLauncher: return .indigo
        case .randomString: return .orange
        case .clipboard: return .blue
        }
    }

    var searchKeywords: [String] {
        switch self {
        case .general: return ["general", "hotkey", "shortcut", "accessibility", "permissions", "spotlight"]
        case .appLauncher: return ["app", "apps", "launcher", "applications", "refresh", "paths", "folders", "shortcut"]
        case .randomString: return ["generator", "generate", "random", "string", "password", "uuid", "hex", "pin", "symbols", "length"]
        case .clipboard: return ["clipboard", "history", "retention", "paste", "clear", "days", "shortcut", "hotkey"]
        }
    }
}

struct SettingsView: View {
    @Bindable var settings: SettingsStore
    let appLauncher: AppLauncher
    let clipboardStore: ClipboardStore

    @State private var selectedSection: SettingsSection? = .general
    @State private var searchText: String = ""
    @State private var sampleString: String = ""
    @State private var accessibilityGranted: Bool = WindowManager.isAccessibilityTrusted()

    private var filteredSections: [SettingsSection] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return SettingsSection.allCases }
        return SettingsSection.allCases.filter { section in
            section.title.lowercased().contains(trimmed)
                || section.searchKeywords.contains { $0.contains(trimmed) }
        }
    }

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            sidebar
                .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 240)
        } detail: {
            detailView
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle((selectedSection ?? .general).title)
        }
        .toolbar(removing: .sidebarToggle)
        .frame(minWidth: 620, minHeight: 400)
        .onAppear {
            refreshSample()
            accessibilityGranted = WindowManager.isAccessibilityTrusted()
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List(filteredSections, selection: $selectedSection) { section in
            HStack(spacing: 10) {
                sidebarBadge(symbol: section.symbolName, color: section.badgeColor)
                Text(section.title)
                    .font(.system(size: 13))
            }
            .padding(.vertical, 2)
            .tag(section)
        }
        .listStyle(.sidebar)
        .searchable(text: $searchText, placement: .sidebar, prompt: "Search Settings")
    }

    private func sidebarBadge(symbol: String, color: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(color.gradient)
                .frame(width: 22, height: 22)
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detailView: some View {
        switch selectedSection ?? .general {
        case .general:
            generalPane
        case .appLauncher:
            appLauncherPane
        case .randomString:
            randomStringPane
        case .clipboard:
            clipboardPane
        }
    }

    private var appLauncherPane: some View {
        Form {
            Section("Shortcut") {
                LabeledContent {
                    OptionalHotkeyRecorderView(hotkey: $settings.appLauncherHotkey)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Open Apps")
                        Text("Opens CmdBar directly in Apps.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Applications") {
                LabeledContent {
                    HStack(spacing: 10) {
                        Text("\(appLauncher.apps.count) indexed")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Button("Refresh Applications") {
                            appLauncher.refresh()
                        }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Application Index")
                        Text("Re-scan configured folders for newly installed or removed apps.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Search Paths") {
                ForEach(settings.appSearchPaths, id: \.self) { path in
                    HStack {
                        Image(systemName: "folder")
                            .foregroundStyle(.secondary)
                        Text(path)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button {
                            settings.appSearchPaths.removeAll { $0 == path }
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Remove folder")
                    }
                }

                HStack {
                    Button("Add Folder…") {
                        addSearchFolder()
                    }
                    Spacer()
                    if settings.appSearchPaths != SettingsStore.defaultAppSearchPaths {
                        Button("Reset to Defaults") {
                            settings.appSearchPaths = SettingsStore.defaultAppSearchPaths
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func addSearchFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Add"
        if panel.runModal() == .OK, let url = panel.url {
            let path = url.standardizedFileURL.path
            if !settings.appSearchPaths.contains(path) {
                settings.appSearchPaths.append(path)
            }
        }
    }

    private var generalPane: some View {
        Form {
            Section("Launcher Hotkey") {
                LabeledContent {
                    HotkeyRecorderView(hotkey: $settings.hotkey)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Toggle CmdBar")
                        Text("Disable Spotlight's ⌘Space shortcut in System Settings → Keyboard → Keyboard Shortcuts to avoid conflicts.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Permissions") {
                LabeledContent {
                    HStack(spacing: 8) {
                        Image(systemName: accessibilityGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(accessibilityGranted ? .green : .orange)
                        Text(accessibilityGranted ? "Granted" : "Not Granted")
                            .foregroundStyle(accessibilityGranted ? .secondary : .primary)
                        Button("Open Settings") {
                            WindowManager.openAccessibilitySettings()
                        }
                        Button("Recheck") {
                            accessibilityGranted = WindowManager.isAccessibilityTrusted()
                        }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Accessibility")
                        Text("Required for window positioning/sizing, open window search, and auto-pasting clipboard entries.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var randomStringPane: some View {
        Form {
            Section("Default Lengths") {
                Stepper(
                    value: $settings.randomStringOptions.length,
                    in: RandomStringGenerator.minLength...RandomStringGenerator.maxLength
                ) {
                    LabeledContent("String") {
                        Text("\(settings.randomStringOptions.length)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .onChange(of: settings.randomStringOptions) { _, _ in
                    refreshSample()
                }

                Stepper(
                    value: $settings.randomStringOptions.pinLength,
                    in: RandomStringGenerator.minLength...RandomStringGenerator.maxLength
                ) {
                    LabeledContent("PIN") {
                        Text("\(settings.randomStringOptions.pinLength)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }

                Stepper(
                    value: $settings.randomStringOptions.hexLength,
                    in: RandomStringGenerator.minLength...RandomStringGenerator.maxLength
                ) {
                    LabeledContent("Hex") {
                        Text("\(settings.randomStringOptions.hexLength)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("String Characters") {
                Toggle("Lowercase (a–z)", isOn: $settings.randomStringOptions.includeLowercase)
                Toggle("Uppercase (A–Z)", isOn: $settings.randomStringOptions.includeUppercase)
                Toggle("Digits (0–9)", isOn: $settings.randomStringOptions.includeDigits)
                Toggle("Symbols (!@#$…)", isOn: $settings.randomStringOptions.includeSymbols)
                Toggle(isOn: $settings.randomStringOptions.excludeAmbiguous) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Exclude ambiguous characters")
                        Text("Omits 0, O, o, 1, l, I, and |")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Preview") {
                HStack(spacing: 12) {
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
            }
        }
        .formStyle(.grouped)
    }

    private var clipboardPane: some View {
        Form {
            Section("Shortcut") {
                LabeledContent {
                    OptionalHotkeyRecorderView(hotkey: $settings.clipboardHistoryHotkey)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Open Clipboard History")
                        Text("Opens CmdBar directly in Clipboard History.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("History") {
                Stepper(
                    value: $settings.clipboardRetentionDays,
                    in: 1...365
                ) {
                    LabeledContent("Retention") {
                        Text("\(settings.clipboardRetentionDays) days")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }

                Toggle(isOn: $settings.autoPasteOnSelect) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Auto-paste on Enter")
                        Text("Automatically sends ⌘V into the previously focused app when selecting an item.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Storage") {
                LabeledContent {
                    HStack(spacing: 10) {
                        Text("\(clipboardStore.entries.count) entries")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Button("Clear History", role: .destructive) {
                            clipboardStore.clearAll()
                        }
                        .disabled(clipboardStore.entries.isEmpty)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Clipboard Database")
                        Text("Stored locally in Application Support. Press ⌘⌫ in CmdBar to delete individual items.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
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
