import AppKit
import SwiftUI

struct LauncherView: View {
    @Bindable var viewModel: LauncherViewModel
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            searchBar

            Divider()
                .opacity(0.35)

            if let app = viewModel.uninstallingApp {
                appUninstallView(app: app)
            } else if let preview = viewModel.activeGeneratorPreview {
                generatorPreviewView(preview: preview)
            } else if viewModel.results.isEmpty {
                emptyState
            } else if viewModel.isEmojiGridActive {
                emojiGrid
            } else {
                resultsList
            }

            Divider()
                .opacity(0.35)

            footerBar
        }
        .frame(width: 680, height: 460)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.primary.opacity(0.14), lineWidth: 1)
        )
        .onAppear {
            isSearchFocused = true
        }
        .onChange(of: viewModel.isSearchInputDisabled) { _, isDisabled in
            if !isDisabled {
                DispatchQueue.main.async {
                    isSearchFocused = true
                }
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            if let breadcrumb = viewModel.breadcrumbTitle {
                Button {
                    viewModel.navigateBack()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                        Text(breadcrumb)
                            .font(.system(size: 12, weight: .medium))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.18), in: Capsule())
                    .foregroundStyle(.primary)
                }
                .buttonStyle(.plain)
                .help("Back (⎋)")
            } else {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            TextField(
                viewModel.searchPlaceholder,
                text: $viewModel.query
            )
            .textFieldStyle(.plain)
            .font(.system(size: 18, weight: .regular))
            .disabled(viewModel.isSearchInputDisabled)
            .focused($isSearchFocused)
            .onSubmit {
                viewModel.executeSelected()
            }

            if !viewModel.query.isEmpty {
                Button {
                    viewModel.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var resultsList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(Array(viewModel.results.enumerated()), id: \.element.id) { index, result in
                        ResultRowView(
                            result: result,
                            isSelected: index == viewModel.selectedIndex,
                            onSelect: {
                                viewModel.selectedIndex = index
                                viewModel.execute(result)
                            }
                        )
                        .id(result.id)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
            .onChange(of: viewModel.selectedIndex) { _, newIndex in
                if viewModel.results.indices.contains(newIndex) {
                    withAnimation(.easeOut(duration: 0.08)) {
                        proxy.scrollTo(viewModel.results[newIndex].id, anchor: .center)
                    }
                }
            }
        }
    }

    private func appUninstallView(app: AppItem) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: viewModel.apps.icon(for: app))
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 32, height: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name)
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                    Text(app.bundleIdentifier ?? app.url.path)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer()

                if !viewModel.isScanningUninstall {
                    let selectedCount = viewModel.uninstallSelectedCount
                    let totalCount = viewModel.uninstallItems.count
                    let sizeText = ByteCountFormatter.string(
                        fromByteCount: viewModel.uninstallSelectedBytes,
                        countStyle: .file
                    )
                    Text("\(selectedCount) of \(totalCount) · \(sizeText)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Divider()
                .opacity(0.35)

            if viewModel.isScanningUninstall {
                VStack(spacing: 10) {
                    Spacer()
                    ProgressView()
                        .controlSize(.regular)
                    Text("Scanning related files…")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(viewModel.uninstallItems.enumerated()), id: \.element.id) { index, item in
                                UninstallItemRowView(
                                    item: item,
                                    isHighlighted: index == viewModel.uninstallSelectedIndex
                                ) {
                                    viewModel.uninstallSelectedIndex = index
                                    viewModel.toggleUninstallItem(id: item.id)
                                }
                                .id(item.id)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                    }
                    .onChange(of: viewModel.uninstallSelectedIndex) { _, newIndex in
                        if viewModel.uninstallItems.indices.contains(newIndex) {
                            withAnimation(.easeOut(duration: 0.1)) {
                                proxy.scrollTo(viewModel.uninstallItems[newIndex].id, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func generatorPreviewView(preview: GeneratorPreview) -> some View {
        ScrollView {
            VStack {
                Spacer(minLength: 0)
                Text(preview.value)
                    .font(.system(size: 18, weight: .medium, design: .monospaced))
                    .lineSpacing(6)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 332)
        }
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.primary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
        )
        .padding(12)
        .contentShape(Rectangle())
        .onTapGesture {
            viewModel.executeSelected()
        }
    }

    private var emojiGrid: some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 6),
            count: LauncherViewModel.emojiGridColumns
        )

        return ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(Array(viewModel.results.enumerated()), id: \.element.id) { index, result in
                        EmojiTileView(
                            result: result,
                            isSelected: index == viewModel.selectedIndex,
                            onSelect: {
                                viewModel.selectedIndex = index
                                viewModel.execute(result)
                            }
                        )
                        .id(result.id)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .onChange(of: viewModel.selectedIndex) { _, newIndex in
                if viewModel.results.indices.contains(newIndex) {
                    withAnimation(.easeOut(duration: 0.08)) {
                        proxy.scrollTo(viewModel.results[newIndex].id, anchor: .center)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            if viewModel.isLoadingScript {
                ProgressView()
                    .controlSize(.regular)
            } else {
                Image(systemName: viewModel.emptyStateActionTitle != nil ? "exclamationmark.triangle" : "magnifyingglass")
                    .font(.system(size: 28))
                    .foregroundStyle(.tertiary)
            }
            Text(viewModel.emptyStateMessage ?? "No matching results")
                .font(.headline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            if let actionTitle = viewModel.emptyStateActionTitle {
                Button(actionTitle) {
                    viewModel.triggerEmptyStateAction()
                }
                .buttonStyle(.bordered)
            } else if viewModel.emptyStateMessage == nil {
                Text("Try typing an app name, command, or window layout.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            if let status = viewModel.statusMessage {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if let preview = viewModel.activeGeneratorPreview {
                Text(preview.label)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else if viewModel.isEmojiGridActive, let selected = viewModel.selectedResult {
                HStack(spacing: 6) {
                    if let glyph = selected.emojiGlyph {
                        Text(glyph)
                            .font(.system(size: 14))
                    }
                    Text(selected.title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let badge = selected.badge {
                        Text("· \(badge)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            } else if !Windows.isAccessibilityTrusted() {
                Button {
                    Windows.openAccessibilitySettings()
                } label: {
                    Label("Enable Accessibility for Window & Auto-Paste", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
            } else {
                Text("CmdBar")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            HStack(spacing: 10) {
                ForEach(viewModel.footerHints) { hint in
                    shortcutHint(hint.key, hint.label)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func shortcutHint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .font(.caption2.monospaced().weight(.semibold))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

private struct UninstallItemRowView: View {
    let item: AppUninstallItem
    let isHighlighted: Bool
    let onToggle: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: item.isSelected ? "checkmark.square.fill" : "square")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(
                    isHighlighted ? Color.white : (item.isSelected ? Color.accentColor : .secondary)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayPath)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(
                        isHighlighted ? Color.white : (item.isSelected ? .primary : .secondary)
                    )
                    .lineLimit(1)
                    .truncationMode(.middle)

                Text(item.kind)
                    .font(.system(size: 11))
                    .foregroundStyle(isHighlighted ? Color.white.opacity(0.8) : .secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(item.formattedSize)
                .font(.caption.monospacedDigit())
                .foregroundStyle(isHighlighted ? Color.white.opacity(0.85) : .secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    isHighlighted
                        ? Color.accentColor
                        : (isHovered ? Color.primary.opacity(0.06) : .clear)
                )
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggle)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

private struct EmojiTileView: View {
    let result: SearchResult
    let isSelected: Bool
    let onSelect: () -> Void

    @State private var isHovered = false

    var body: some View {
        Text(result.emojiGlyph ?? "")
            .font(.system(size: 32))
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.22) : (isHovered ? Color.primary.opacity(0.06) : Color.primary.opacity(0.03)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.55) : .clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
            .help(result.title)
            .onTapGesture(perform: onSelect)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

private struct ResultRowView: View {
    let result: SearchResult
    let isSelected: Bool
    let onSelect: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 12) {
            iconView

            VStack(alignment: .leading, spacing: 2) {
                Text(result.title)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(result.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(isSelected ? Color.primary.opacity(0.75) : Color.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            let badgeText = result.badge ?? result.category.rawValue
            if !badgeText.isEmpty {
                Text(badgeText)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(
                        (isSelected ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.07)),
                        in: Capsule()
                    )
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.18) : (isHovered ? Color.primary.opacity(0.05) : .clear))
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .onHover { hovering in
            isHovered = hovering
        }
    }

    @ViewBuilder
    private var iconView: some View {
        if let appIcon = result.appIcon {
            Image(nsImage: appIcon)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 26, height: 26)
        } else if let emojiGlyph = result.emojiGlyph {
            Text(emojiGlyph)
                .font(.system(size: 19))
                .frame(width: 26, height: 26)
                .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        } else {
            Image(systemName: result.symbolName ?? "sparkles")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(symbolForegroundColor)
                .frame(width: 26, height: 26)
                .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
    }

    private var symbolForegroundColor: Color {
        if let color = result.symbolColor {
            switch color {
            case .red: return .red
            case .orange: return .orange
            case .yellow: return .yellow
            case .green: return .green
            case .blue: return .blue
            case .purple: return .purple
            case .gray: return .secondary
            }
        }
        return isSelected ? Color.accentColor : .secondary
    }
}
