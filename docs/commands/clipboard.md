# Clipboard

SQLite-backed clipboard history for copied text and file URLs.

## Features

- **Local Persistence**: Stored in
  `~/Library/Application Support/CmdBar/clipboard.sqlite` with configurable
  retention (default **30 days**).
- **Deduplication**: Re-copying an existing entry moves it back to the top
  instead of creating duplicates.
- **Privacy Filtering**: Automatically ignores concealed, transient, and
  auto-generated pasteboard entries (including password managers such as
  1Password) and skips CmdBar's own pasteboard writes.
- **Auto-Paste**: Pressing `↩` copies and sends `⌘V` into the previously active
  app (when **Auto-paste on Enter** is enabled).

## Shortcuts

| Shortcut | Action                                |
| -------- | ------------------------------------- |
| `↩`      | Copy and auto-paste into previous app |
| `⌘↩`     | Copy to clipboard only                |
| `⌘⌫`     | Delete selected clipboard entry       |
| `⌘Y`     | Toggle split-pane preview             |

## Settings (`Settings → Clipboard`)

- Optional global shortcut (**Toggle Clipboard**)
- Retention period in days
- **Clear** button
