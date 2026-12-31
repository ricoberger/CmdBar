import AppKit
import Contacts
import Foundation
import Observation

// MARK: - Access State

nonisolated enum ContactsAccessState: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
}

// MARK: - Models

nonisolated struct ContactLabeledValue: Hashable, Sendable {
    let label: String
    let value: String
}

nonisolated enum ContactFieldKind: String, Hashable, Sendable {
    case email
    case phone
    case address
    case url
    case birthday
    case organization
    case note
    case openInContacts

    var symbolName: String {
        switch self {
        case .email: return "envelope"
        case .phone: return "phone"
        case .address: return "mappin.and.ellipse"
        case .url: return "globe"
        case .birthday: return "gift"
        case .organization: return "building.2"
        case .note: return "note.text"
        case .openInContacts: return "person.crop.circle"
        }
    }

    var secondaryActionTitle: String? {
        switch self {
        case .email: return "Send Email"
        case .phone: return "Call"
        case .address: return "Open in Maps"
        case .url: return "Open URL"
        case .birthday, .organization, .note, .openInContacts: return nil
        }
    }
}

nonisolated struct ContactFieldItem: Identifiable, Hashable, Sendable {
    let id: String
    let contactIdentifier: String
    let kind: ContactFieldKind
    let label: String
    let value: String
    let actionURL: URL?

    var secondaryActionTitle: String? {
        actionURL != nil ? kind.secondaryActionTitle : nil
    }
}

nonisolated struct ContactItem: Identifiable, Hashable, Sendable {
    let id: String
    let displayName: String
    let givenName: String
    let familyName: String
    let nickname: String
    let organizationName: String
    let jobTitle: String
    let departmentName: String
    let emails: [ContactLabeledValue]
    let phoneNumbers: [ContactLabeledValue]
    let postalAddresses: [ContactLabeledValue]
    let urls: [ContactLabeledValue]
    let birthdayText: String?
    let note: String?
    let thumbnailImageData: Data?

    var initials: String {
        let first = givenName.trimmingCharacters(in: .whitespacesAndNewlines).first
        let last = familyName.trimmingCharacters(in: .whitespacesAndNewlines).first
        if let first, let last {
            return "\(first)\(last)".uppercased()
        }
        let words = displayName
            .split(whereSeparator: { $0.isWhitespace })
            .prefix(2)
        let letters = words.compactMap { $0.first }
        if !letters.isEmpty {
            return String(letters).uppercased()
        }
        return "?"
    }

    var organizationSummary: String? {
        let parts = [jobTitle, departmentName, organizationName]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !parts.isEmpty else { return nil }
        // Avoid duplicating displayName when contact is a company-only card.
        if parts.count == 1 && parts[0].caseInsensitiveCompare(displayName) == .orderedSame {
            return nil
        }
        return parts.joined(separator: " · ")
    }

    var subtitle: String {
        if let org = organizationSummary {
            return org
        }
        if let email = emails.first?.value, !email.isEmpty {
            return email
        }
        if let phone = phoneNumbers.first?.value, !phone.isEmpty {
            return phone
        }
        if !nickname.isEmpty {
            return nickname
        }
        return ""
    }

    var openInContactsURL: URL? {
        ContactsURLBuilder.openInContactsURL(identifier: id)
    }

    func fieldItems() -> [ContactFieldItem] {
        var items: [ContactFieldItem] = []

        for (idx, email) in emails.enumerated() {
            let label = email.label.isEmpty ? "Email" : "\(email.label) Email"
            items.append(ContactFieldItem(
                id: "\(id):email:\(idx)",
                contactIdentifier: id,
                kind: .email,
                label: label,
                value: email.value,
                actionURL: ContactsURLBuilder.mailtoURL(for: email.value)
            ))
        }

        for (idx, phone) in phoneNumbers.enumerated() {
            let label = phone.label.isEmpty ? "Phone" : phone.label
            items.append(ContactFieldItem(
                id: "\(id):phone:\(idx)",
                contactIdentifier: id,
                kind: .phone,
                label: label,
                value: phone.value,
                actionURL: ContactsURLBuilder.telURL(for: phone.value)
            ))
        }

        for (idx, address) in postalAddresses.enumerated() {
            let label = address.label.isEmpty ? "Address" : "\(address.label) Address"
            items.append(ContactFieldItem(
                id: "\(id):address:\(idx)",
                contactIdentifier: id,
                kind: .address,
                label: label,
                value: address.value,
                actionURL: ContactsURLBuilder.mapsURL(for: address.value)
            ))
        }

        for (idx, urlItem) in urls.enumerated() {
            let label = urlItem.label.isEmpty ? "Website" : urlItem.label
            items.append(ContactFieldItem(
                id: "\(id):url:\(idx)",
                contactIdentifier: id,
                kind: .url,
                label: label,
                value: urlItem.value,
                actionURL: ContactsURLBuilder.webURL(for: urlItem.value)
            ))
        }

        if let birthdayText, !birthdayText.isEmpty {
            items.append(ContactFieldItem(
                id: "\(id):birthday",
                contactIdentifier: id,
                kind: .birthday,
                label: "Birthday",
                value: birthdayText,
                actionURL: nil
            ))
        }

        if let org = organizationSummary {
            items.append(ContactFieldItem(
                id: "\(id):organization",
                contactIdentifier: id,
                kind: .organization,
                label: "Organization",
                value: org,
                actionURL: nil
            ))
        }

        if let note, !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            items.append(ContactFieldItem(
                id: "\(id):note",
                contactIdentifier: id,
                kind: .note,
                label: "Notes",
                value: note.trimmingCharacters(in: .whitespacesAndNewlines),
                actionURL: nil
            ))
        }

        items.append(ContactFieldItem(
            id: "\(id):open",
            contactIdentifier: id,
            kind: .openInContacts,
            label: "Contacts",
            value: "Open in Contacts",
            actionURL: openInContactsURL
        ))

        return items
    }

    /// Scores this contact against a search query across name, nickname, organization,
    /// emails, phones (including digit-only matching), addresses, and notes.
    func searchScore(for query: String) -> Int? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }

        var best: Int?
        func consider(_ score: Int?, bonus: Int) {
            guard let score else { return }
            let total = score + bonus
            if let current = best {
                best = max(current, total)
            } else {
                best = total
            }
        }

        consider(FuzzyMatcher.score(query: trimmed, candidate: displayName), bonus: 400)
        if !nickname.isEmpty {
            consider(FuzzyMatcher.score(query: trimmed, candidate: nickname), bonus: 320)
        }
        if !organizationName.isEmpty {
            consider(FuzzyMatcher.score(query: trimmed, candidate: organizationName), bonus: 260)
        }
        if !jobTitle.isEmpty {
            consider(FuzzyMatcher.score(query: trimmed, candidate: jobTitle), bonus: 200)
        }
        if !departmentName.isEmpty {
            consider(FuzzyMatcher.score(query: trimmed, candidate: departmentName), bonus: 180)
        }

        for email in emails {
            consider(FuzzyMatcher.score(query: trimmed, candidate: email.value), bonus: 240)
        }

        let queryDigits = ContactsFormatting.digitsOnly(trimmed)
        for phone in phoneNumbers {
            consider(FuzzyMatcher.score(query: trimmed, candidate: phone.value), bonus: 220)
            if queryDigits.count >= 3 {
                let phoneDigits = ContactsFormatting.digitsOnly(phone.value)
                if phoneDigits.contains(queryDigits) {
                    consider(250, bonus: 220)
                }
            }
        }

        for address in postalAddresses {
            consider(FuzzyMatcher.score(query: trimmed, candidate: address.value), bonus: 140)
        }

        if let note, !note.isEmpty {
            consider(FuzzyMatcher.score(query: trimmed, candidate: note), bonus: 100)
        }

        return best
    }
}

// MARK: - Formatting & URL Builders

nonisolated enum ContactsFormatting {
    static func digitsOnly(_ text: String) -> String {
        String(text.filter { $0.isNumber })
    }

    static func formattedLabel(_ rawLabel: String?) -> String {
        guard let rawLabel, !rawLabel.isEmpty else { return "" }
        let localized = CNLabeledValue<NSString>.localizedString(forLabel: rawLabel)
        let cleaned = localized.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return "" }
        return cleaned.prefix(1).uppercased() + cleaned.dropFirst()
    }

    static func formattedBirthday(_ components: DateComponents?) -> String? {
        guard let components, let month = components.month, let day = components.day else {
            return nil
        }
        var cal = Calendar.current
        if let calendar = components.calendar {
            cal = calendar
        }
        let formatter = DateFormatter()
        formatter.locale = .current
        if let year = components.year, year > 1, let date = cal.date(from: components) {
            formatter.dateStyle = .long
            formatter.timeStyle = .none
            return formatter.string(from: date)
        }
        var noYear = DateComponents()
        noYear.year = 2000 // leap year so Feb 29 formats cleanly
        noYear.month = month
        noYear.day = day
        guard let date = cal.date(from: noYear) else { return nil }
        formatter.setLocalizedDateFormatFromTemplate("MMMMd")
        return formatter.string(from: date)
    }

    static func formattedPostalAddress(_ address: CNPostalAddress) -> String {
        let formatted = CNPostalAddressFormatter.string(from: address, style: .mailingAddress)
        return formatted
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }
}

nonisolated enum ContactsURLBuilder {
    static func openInContactsURL(identifier: String) -> URL? {
        let trimmed = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let allowed = CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))
        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: allowed) ?? trimmed
        return URL(string: "addressbook://\(encoded)")
    }

    static func mailtoURL(for email: String) -> URL? {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = trimmed
        return components.url
    }

    static func telURL(for phone: String) -> URL? {
        let trimmed = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let cleaned = trimmed.filter { $0.isNumber || $0 == "+" }
        guard !cleaned.isEmpty else { return nil }
        return URL(string: "tel:\(cleaned)")
    }

    static func mapsURL(for address: String) -> URL? {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var components = URLComponents()
        components.scheme = "maps"
        components.queryItems = [URLQueryItem(name: "q", value: trimmed)]
        return components.url
    }

    static func webURL(for raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let url = URL(string: trimmed), let scheme = url.scheme, !scheme.isEmpty {
            return url
        }
        return URL(string: "https://\(trimmed)")
    }
}

// MARK: - Contacts Manager

@Observable
final class ContactsManager {
    private(set) var contacts: [ContactItem] = []
    private(set) var accessState: ContactsAccessState
    private(set) var isLoading: Bool = false
    private(set) var hasLoadedOnce: Bool = false

    var onContactsChanged: (() -> Void)?
    var onAccessChanged: (() -> Void)?

    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private nonisolated(unsafe) var storeChangeObserver: NSObjectProtocol?

    init() {
        self.accessState = Self.currentAccessState()
    }

    deinit {
        if let observer = storeChangeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    private func startObservingStoreChangesIfNeeded() {
        guard storeChangeObserver == nil else { return }
        storeChangeObserver = NotificationCenter.default.addObserver(
            forName: .CNContactStoreDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.refreshAccessState()
                if self.accessState == .authorized {
                    self.reload()
                }
            }
        }
    }

    // MARK: - Permissions

    static func currentAccessState() -> ContactsAccessState {
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .authorized:
            return .authorized
        case .notDetermined:
            return .notDetermined
        case .denied, .restricted:
            return .denied
        @unknown default:
            return .denied
        }
    }

    static func openContactsPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Contacts") {
            NSWorkspace.shared.open(url)
        }
    }

    @discardableResult
    func refreshAccessState() -> ContactsAccessState {
        let updated = Self.currentAccessState()
        if updated != accessState {
            accessState = updated
            onAccessChanged?()
        }
        return updated
    }

    func requestAccess() async -> Bool {
        let store = CNContactStore()
        let granted: Bool = await withCheckedContinuation { continuation in
            store.requestAccess(for: .contacts) { granted, _ in
                continuation.resume(returning: granted)
            }
        }
        accessState = Self.currentAccessState()
        onAccessChanged?()
        if granted || accessState == .authorized {
            reload()
            return true
        }
        return false
    }

    // MARK: - Loading

    func loadIfNeeded() {
        let current = refreshAccessState()
        guard current == .authorized else {
            contacts = []
            return
        }
        if !hasLoadedOnce && !isLoading {
            reload()
        }
    }

    func reload() {
        let current = refreshAccessState()
        guard current == .authorized else {
            contacts = []
            isLoading = false
            return
        }

        startObservingStoreChangesIfNeeded()
        loadTask?.cancel()
        isLoading = true

        loadTask = Task { [weak self] in
            let fetched = await Task.detached(priority: .userInitiated) {
                Self.fetchContactsSnapshot()
            }.value

            guard !Task.isCancelled, let self else { return }
            self.contacts = fetched
            self.hasLoadedOnce = true
            self.isLoading = false
            self.onContactsChanged?()
        }
    }

    nonisolated static func fetchContactsSnapshot() -> [ContactItem] {
        guard CNContactStore.authorizationStatus(for: .contacts) == .authorized else {
            return []
        }

        let store = CNContactStore()
        let baseKeys: [CNKeyDescriptor] = [
            CNContactIdentifierKey as CNKeyDescriptor,
            CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactMiddleNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactNicknameKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactJobTitleKey as CNKeyDescriptor,
            CNContactDepartmentNameKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactPostalAddressesKey as CNKeyDescriptor,
            CNContactUrlAddressesKey as CNKeyDescriptor,
            CNContactBirthdayKey as CNKeyDescriptor,
            CNContactThumbnailImageDataKey as CNKeyDescriptor
        ]

        if let withNotes = enumerate(store: store, keys: baseKeys + [CNContactNoteKey as CNKeyDescriptor], includeNotes: true) {
            return withNotes
        }
        return enumerate(store: store, keys: baseKeys, includeNotes: false) ?? []
    }

    private nonisolated static func enumerate(
        store: CNContactStore,
        keys: [CNKeyDescriptor],
        includeNotes: Bool
    ) -> [ContactItem]? {
        let request = CNContactFetchRequest(keysToFetch: keys)
        request.unifyResults = true
        request.sortOrder = .userDefault

        var items: [ContactItem] = []
        do {
            try store.enumerateContacts(with: request) { contact, _ in
                if let item = Self.makeItem(from: contact, includeNotes: includeNotes) {
                    items.append(item)
                }
            }
            return items
        } catch {
            return nil
        }
    }

    private nonisolated static func makeItem(from contact: CNContact, includeNotes: Bool) -> ContactItem? {
        let formattedName = CNContactFormatter.string(from: contact, style: .fullName)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let orgName = contact.organizationName.trimmingCharacters(in: .whitespacesAndNewlines)
        let nickname = contact.nickname.trimmingCharacters(in: .whitespacesAndNewlines)

        let emails = contact.emailAddresses.compactMap { entry -> ContactLabeledValue? in
            let value = (entry.value as String).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { return nil }
            return ContactLabeledValue(label: ContactsFormatting.formattedLabel(entry.label), value: value)
        }

        let phones = contact.phoneNumbers.compactMap { entry -> ContactLabeledValue? in
            let value = entry.value.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { return nil }
            return ContactLabeledValue(label: ContactsFormatting.formattedLabel(entry.label), value: value)
        }

        let addresses = contact.postalAddresses.compactMap { entry -> ContactLabeledValue? in
            let value = ContactsFormatting.formattedPostalAddress(entry.value)
            guard !value.isEmpty else { return nil }
            return ContactLabeledValue(label: ContactsFormatting.formattedLabel(entry.label), value: value)
        }

        let urls = contact.urlAddresses.compactMap { entry -> ContactLabeledValue? in
            let value = (entry.value as String).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { return nil }
            return ContactLabeledValue(label: ContactsFormatting.formattedLabel(entry.label), value: value)
        }

        let displayName: String
        if !formattedName.isEmpty {
            displayName = formattedName
        } else if !orgName.isEmpty {
            displayName = orgName
        } else if !nickname.isEmpty {
            displayName = nickname
        } else if let firstEmail = emails.first?.value {
            displayName = firstEmail
        } else if let firstPhone = phones.first?.value {
            displayName = firstPhone
        } else {
            return nil
        }

        let noteText: String? = if includeNotes, contact.isKeyAvailable(CNContactNoteKey) {
            contact.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : contact.note
        } else {
            nil
        }

        return ContactItem(
            id: contact.identifier,
            displayName: displayName,
            givenName: contact.givenName,
            familyName: contact.familyName,
            nickname: nickname,
            organizationName: orgName,
            jobTitle: contact.jobTitle.trimmingCharacters(in: .whitespacesAndNewlines),
            departmentName: contact.departmentName.trimmingCharacters(in: .whitespacesAndNewlines),
            emails: emails,
            phoneNumbers: phones,
            postalAddresses: addresses,
            urls: urls,
            birthdayText: ContactsFormatting.formattedBirthday(contact.birthday),
            note: noteText,
            thumbnailImageData: contact.thumbnailImageData
        )
    }

    // MARK: - Search & Actions

    func search(query: String) -> [ContactItem] {
        Self.search(contacts: contacts, query: query)
    }

    nonisolated static func search(contacts: [ContactItem], query: String) -> [ContactItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return contacts }

        let scored: [(contact: ContactItem, score: Int, index: Int)] = contacts.enumerated().compactMap { index, contact in
            guard let score = contact.searchScore(for: trimmed) else { return nil }
            return (contact, score, index)
        }

        return scored
            .sorted { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.index < rhs.index
            }
            .map(\.contact)
    }

    func contact(withIdentifier id: String) -> ContactItem? {
        contacts.first(where: { $0.id == id })
    }

    @discardableResult
    func openInContacts(_ contact: ContactItem) -> Bool {
        openInContacts(identifier: contact.id)
    }

    @discardableResult
    func openInContacts(identifier: String) -> Bool {
        guard let url = ContactsURLBuilder.openInContactsURL(identifier: identifier) else {
            return false
        }
        return NSWorkspace.shared.open(url)
    }

    @discardableResult
    func openActionURL(for field: ContactFieldItem) -> Bool {
        guard let url = field.actionURL else { return false }
        return NSWorkspace.shared.open(url)
    }
}
