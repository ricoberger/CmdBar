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

            if viewModel.results.isEmpty {
                emptyState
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
                            },
                            onDeleteClipboard: {
                                if case .clipboard(let entry) = result.kind {
                                    viewModel.deleteClipboardEntry(entry)
                                }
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

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: viewModel.emptyStateActionTitle != nil ? "lock.shield" : "magnifyingglass")
                .font(.system(size: 28))
                .foregroundStyle(.tertiary)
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
            } else if !WindowManager.isAccessibilityTrusted() {
                Button {
                    WindowManager.openAccessibilitySettings()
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
                shortcutHint("↩", "Run")
                if viewModel.selectedResult?.isDeletableClipboardEntry == true {
                    shortcutHint("⌘⌫", "Delete")
                }
                if viewModel.activeGeneratorPreview != nil {
                    shortcutHint("⌘R", "Regenerate")
                }
                shortcutHint("⌘,", "Settings")
                shortcutHint("⎋", viewModel.isInSubView ? "Back" : "Close")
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

private struct ResultRowView: View {
    let result: SearchResult
    let isSelected: Bool
    let onSelect: () -> Void
    let onDeleteClipboard: () -> Void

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

            if result.isDeletableClipboardEntry && (isSelected || isHovered) {
                Button(action: onDeleteClipboard) {
                    Image(systemName: "trash")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(4)
                }
                .buttonStyle(.plain)
                .help("Delete clipboard entry (⌘⌫)")
            }

            Text(result.category.rawValue)
                .font(.caption2.weight(.medium))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(
                    (isSelected ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.07)),
                    in: Capsule()
                )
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
        } else {
            Image(systemName: result.symbolName ?? "sparkles")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                .frame(width: 26, height: 26)
                .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
    }
}
