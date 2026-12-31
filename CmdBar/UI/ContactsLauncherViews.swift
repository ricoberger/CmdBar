import AppKit
import SwiftUI

// MARK: - Contact Avatar

struct ContactAvatarView: View {
    let contact: ContactItem
    let size: CGFloat

    var body: some View {
        if let data = contact.thumbnailImageData, let image = NSImage(data: data) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
                )
        } else {
            ZStack {
                Circle()
                    .fill(Color.primary.opacity(0.10))
                Text(contact.initials)
                    .font(.system(size: max(10, size * 0.40), weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .frame(width: size, height: size)
        }
    }
}

// MARK: - Contact Preview Pane

struct ContactPreviewPane: View {
    let contact: ContactItem

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ContactAvatarView(contact: contact, size: 46)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(contact.displayName)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)

                        if let org = contact.organizationSummary {
                            Text(org)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }

                        if !contact.nickname.isEmpty {
                            Text("\"\(contact.nickname)\"")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    Spacer(minLength: 0)
                }

                Divider()
                    .opacity(0.35)

                VStack(alignment: .leading, spacing: 10) {
                    if !contact.emails.isEmpty {
                        previewSection(title: "Email", symbol: "envelope", items: contact.emails)
                    }

                    if !contact.phoneNumbers.isEmpty {
                        previewSection(title: "Phone", symbol: "phone", items: contact.phoneNumbers)
                    }

                    if !contact.postalAddresses.isEmpty {
                        previewSection(title: "Address", symbol: "mappin.and.ellipse", items: contact.postalAddresses)
                    }

                    if !contact.urls.isEmpty {
                        previewSection(title: "Website", symbol: "globe", items: contact.urls)
                    }

                    if let birthday = contact.birthdayText, !birthday.isEmpty {
                        previewSingleRow(title: "Birthday", symbol: "gift", value: birthday)
                    }

                    if let note = contact.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
                        previewSingleRow(title: "Notes", symbol: "note.text", value: note)
                    }

                    if contact.emails.isEmpty
                        && contact.phoneNumbers.isEmpty
                        && contact.postalAddresses.isEmpty
                        && contact.urls.isEmpty
                        && contact.birthdayText == nil
                        && (contact.note?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
                    {
                        Text("No additional contact details")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
    }

    @ViewBuilder
    private func previewSection(title: String, symbol: String, items: [ContactLabeledValue]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: symbol)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.tertiary)
                        .frame(width: 14, alignment: .center)
                        .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.label.isEmpty ? title : item.label)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.tertiary)
                        Text(item.value)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func previewSingleRow(title: String, symbol: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 11.5))
                .foregroundStyle(.tertiary)
                .frame(width: 14, alignment: .center)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.tertiary)
                Text(value)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
            }
        }
    }
}
