# Contacts

Search your macOS Contacts via Apple's native `Contacts` framework, preview
contact cards side-by-side, copy/auto-paste any field, or trigger native
actions.

## Features

- **Toggleable Contact Card Preview**: Browse and fuzzy-search contacts (with
  thumbnail photos or monogram initials) and press `⌘Y` to toggle a split-pane
  contact card preview on the right (hidden by default).
- **Full-Field Search**: Matches across display name, nickname, company, job
  title, department, email addresses, phone numbers (punctuation-insensitive),
  postal addresses, and notes, respecting macOS's configured Contacts sort
  order.
- **Keyboard Drill-Down**: Press `↩` on a contact to open `Contacts: <Name>`
  with keyboard-navigable rows for every populated field (emails, phones,
  addresses, websites, birthday, organization, notes) plus an **Open in
  Contacts** row.
- **Automatic Sync**: Observes `CNContactStoreDidChange` so updates made in
  Contacts.app or iCloud appear automatically.
- **Opt-In AI Built-in Tools**: Optionally expose read-only `search_contacts`
  and `get_contact` tools to HTTP AI Chat models under **Settings → AI →
  Built-in Tools**.

## Shortcuts

### Contacts List

| Shortcut | Action                                            |
| -------- | ------------------------------------------------- |
| `↩`      | Open contact fields (`Contacts: <Name>`)          |
| `⌘↩`     | Open contact in Apple Contacts (`addressbook://`) |
| `⌘Y`     | Toggle split-pane contact card preview            |
| `⎋`      | Return to root                                    |

### Contact Fields (`Contacts: <Name>`)

| Shortcut | Action                                                                                            |
| -------- | ------------------------------------------------------------------------------------------------- |
| `↩`      | Copy and auto-paste field value (respects **Auto-paste on Enter**), or open **Open in Contacts**  |
| `⌘↩`     | Run native action (`mailto:`, `tel:`, Apple Maps, or browser), or Copy-only for plain text fields |
| `⎋`      | Return to Contacts list                                                                           |

## Permissions & Settings

- **Permission**: Requires **Contacts** access (**Settings → General →
  Permissions**).
- **Settings (`Settings → Contacts`)**: **Enable Contacts** toggle and optional
  global shortcut (**Toggle Contacts**).
