# Keyboard Shortcuts & General Settings

## Navigation & Panel Shortcuts

CmdBar is designed to be operated entirely from the keyboard while keeping focus
in the search field.

| Shortcut                                | Action                                                                                                                                                            |
| --------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `⌘Space`                                | Toggle CmdBar (configurable in **Settings → General**)                                                                                                            |
| `↑` / `↓` or `⌃P` / `⌃N` or `⌃K` / `⌃J` | Move selection up / down                                                                                                                                          |
| `←` / `→` or `⌃H` / `⌃L`                | Move selection left / right (in grid views like **Emoji**)                                                                                                        |
| `↩`                                     | Run primary action (open, launch, paste, enter sub-view)                                                                                                          |
| `⌘↩`                                    | Run secondary action (e.g. copy only, reveal in Finder, join meeting, complete reminder, toggle mail read/unread)                                                 |
| `⇥` / `⇧⇥`                              | Cycle inline dropdown filters, date ranges, or Quick Switch languages                                                                                             |
| `⌘N`                                    | Create a new item (Calendar event, Mail draft, Note, Reminder, or Script form)                                                                                    |
| `⌘R`                                    | Refresh results, regenerate values, or restart Dictation                                                                                                          |
| `⌘S`                                    | Toggle Favorite on selected command (or Watchlist in **Stocks** / Saved Locations in **Weather** / swap languages in **Translator** / swap endpoints in **Maps**) |
| `⌘Y`                                    | Toggle split-pane preview (Clipboard, Contacts, Files, Calendar, Reminders, and Scripts with `preview`)                                                           |
| `⌘⌫`                                    | Delete, remove, or uninstall selected item (Top Commands row, Clipboard entry, Mail message to Trash, Reminder, active Timer, or App uninstall)                   |
| `⌘,`                                    | Open **Settings**                                                                                                                                                 |
| `⎋`                                     | Navigate back one level, or dismiss CmdBar from root                                                                                                              |

> **Note:** Pressing `⌫` only deletes text in the search field — it never
> navigates back.

## Root Search Behavior

- **Empty query**: Displays any available **Update**, active **Timers**, pinned
  **Favorites**, and **Top Commands** (**Recent**, **Most Used**, or
  **Suggested**) at the top, followed by all enabled root **Commands** in
  alphabetical order (with **Settings** last). When no top sections are present,
  only the alphabetical command list is shown without section headers.
- **Typing a query**: Searches enabled root commands, subcommands, custom
  scripts, quicklinks (including `<alias> <arg>` inline triggers), apps, window
  layouts, and inline Calculator / Converter expressions.
- **Fallbacks**: When nothing matches locally, CmdBar offers **Ask AI** (if
  enabled) and fallback-enabled **Quicklinks** (defaulting to Google and
  GitHub).
- Individual files, clipboard entries, open windows, menu bar items, emojis, and
  Safari tabs/bookmarks stay inside their respective views to keep root search
  fast and noise-free.

## General Settings (`⌘,`)

Open **Settings → General** to configure:

- **Toggle CmdBar**: Global shortcut to show/hide the panel.
- **Launch at login**: Automatically start CmdBar when signing in to macOS.
- **Auto-paste on Enter**: Enabled by default. Automatically sends `⌘V` into the
  previously active app when pressing `↩` in Clipboard, Contacts, Developer
  Tools, Dictation, Emoji, Calculator, Converter, Translator, and Script `copy`
  actions. Pressing `⌘↩` always copies without pasting.
- **Display**: Choose which screen CmdBar opens on — **Primary Display**,
  **Mouse Display**, or **Active Window Display**.
- **Top Commands**: Choose how automatically ranked commands appear above the
  alphabetical list (**Off**, **Recent**, **Most Used**, or **Suggested**
  frecency), set how many items to show (`3`, `5`, `8`, or `10`), or **Clear**
  local usage history. Usage history stays local and is excluded from settings
  exports.
- **Favorites**: Reorder or remove commands pinned with `⌘S` in the launcher.
  Favorites appear above **Top Commands** (deduplicated from **Top Commands**)
  and are included in settings exports.
- **Backup (Export / Import)**: Export your CmdBar configuration (hotkeys,
  enabled commands, quicklinks, scripts folder, exclusions, window settings,
  etc.) to a JSON file and import it on another Mac. Keychain secrets (AI API
  keys and MCP server secrets) are intentionally excluded from exports.
- **Updates**: Check for new releases on GitHub.
- **Enable / Disable Commands**: Every feature pane in Settings starts with an
  **Enable `<Feature>`** toggle. Disabling a feature hides it from root overview
  and search, unregisters its hotkeys, and disables its background/menu-bar
  items.
