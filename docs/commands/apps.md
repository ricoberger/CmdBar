# Apps

Fuzzy search, launch, and uninstall installed macOS applications.

## Features

- **Root & Sub-view Search**: Installed apps are searchable directly from root
  search as well as inside the **Apps** view.
- **Configurable Search Paths**: By default scans:
  - `/Applications`
  - `/System/Applications`
  - `/System/Applications/Utilities`
  - `/System/Library/CoreServices/Applications`
  - `~/Applications`
- **AppCleaner-style Uninstall (`⌘⌫`)**: Press `⌘⌫` on any non-system app to
  open an in-panel checklist showing the `.app` bundle and related files under
  `~/Library/…` with sizes and checkboxes, then move selected items to the
  Trash. (Disabled for `/System/` apps.)

## Shortcuts

| Shortcut | Action                   |
| -------- | ------------------------ |
| `↩`      | Launch application       |
| `⌘⌫`     | Open uninstall checklist |

## Settings (`Settings → Apps`)

- Optional direct global shortcut (**Toggle Apps**)
- Manual **Refresh Applications** index button
- Add, remove, or reset application search paths
