# Safari

Search and open your Safari tabs, bookmarks, Reading List items, and browsing
history.

## Subcommands

All subcommands are searchable directly from root search or under **Safari**:

- **Safari: Tabs** — List and focus open Safari tabs across windows via
  AppleScript / Automation.
- **Safari: Bookmarks** — Fuzzy search bookmarks from
  `~/Library/Safari/Bookmarks.plist` and open them in Safari.
- **Safari: Reading List** — Fuzzy search Reading List entries from
  `~/Library/Safari/Bookmarks.plist` and open them in Safari.
- **Safari: History** — Search browsing history from
  `~/Library/Safari/History.db` (and any Safari Profile databases under
  `~/Library/Containers/com.apple.Safari/Data/Library/Safari/Profiles/*/History.db`),
  deduplicated by URL and ordered by most recent visit, with an inline
  search-bar range dropdown (**All Time**, **Today**, **Yesterday**, **Last 7
  Days**, **Last 30 Days**).

## Shortcuts

| Shortcut   | Action                                                                                   |
| ---------- | ---------------------------------------------------------------------------------------- |
| `↩`        | Focus selected tab (**Tabs**) or open URL (**Bookmarks**, **Reading List**, **History**) |
| `⌘↩`       | Copy URL (**Bookmarks**, **Reading List**, **History**)                                  |
| `⇥` / `⇧⇥` | Cycle time range (**History**)                                                           |

## Permissions & Settings

- **Permissions**:
  - **Automation (Safari)**: Prompted automatically when using **Safari: Tabs**.
  - **Full Disk Access**: Required for **Safari: Bookmarks**, **Safari: Reading
    List**, and **Safari: History** to read `~/Library/Safari/Bookmarks.plist`
    and `~/Library/Safari/History.db` (including Safari Profile databases).
- **Settings (`Settings → Safari`)**: Optional direct global shortcuts for
  **Safari: Tabs**, **Safari: Bookmarks**, **Safari: Reading List**, and
  **Safari: History**.
