# Mail

Search Apple Mail messages across your Inbox and saved folders, triage unread
messages, and compose new drafts directly from CmdBar.

## Features

- **Fast Read-Only Search**: Queries Apple Mail's local `Envelope Index` SQLite
  database in read-only mode without launching Mail.app. Empty queries show the
  most recent messages for the active filter; typing searches across the entire
  database (subject, sender name/address, snippet, and folder name).
- **Inline Filter Dropdown**: Switch between **Inbox**, **Unread**, **Flagged**,
  **Sent**, and **All Mail** (excluding Trash and Junk) using the search-bar
  dropdown (`⇥` / `⇧⇥`).
- **Quick Triage**: Toggle read/unread (`⌘↩`) or move messages to Trash (`⌘⌫`)
  via AppleScript.
- **In-Panel Draft Compose**: Press `⌘N` to compose an email (From account, To,
  Subject, Body) and open a pre-filled draft window in Apple Mail for review and
  sending.
- **Menu Bar Item**: Optional **Show in menu bar** toggle displays the unread
  Inbox count with a dropdown of recent unread messages (click to open in Mail,
  `⌘`-click to mark as read).
- **AI Built-in Tools**: Opt-in **Mail** tool in **Settings → AI → Built-in
  Tools** exposes `list_messages`, `get_message` (plain-text body from `.emlx`),
  `create_draft`, and `set_read_status`.

## Shortcuts

| Shortcut   | Action                                    |
| ---------- | ----------------------------------------- |
| `↩`        | Open message in Apple Mail (`message://`) |
| `⌘↩`       | Toggle read / unread                      |
| `⌘⌫`       | Move message to Trash                     |
| `⇥` / `⇧⇥` | Cycle filters                             |
| `⌘N`       | Compose a new email draft                 |
| `⌘R`       | Refresh messages                          |

## Permissions & Settings

- **Permissions**: Requires **Full Disk Access** to read `Envelope Index` and
  local `.emlx` files, and **Automation (Mail)** when toggling read/unread,
  moving messages to Trash, or opening a draft via AppleScript.
- **Settings (`Settings → Mail`)**: Enable/disable Mail, optional global
  shortcut (**Toggle Mail**), **Default Filter**, and **Show in menu bar**.
