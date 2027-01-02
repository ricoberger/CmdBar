<div align="center">
  <img src="docs/assets/appicon.png" width="128" height="128" alt="CmdBar App Icon" />
  <h1>CmdBar</h1>
  <p>A lightweight, native macOS Spotlight / Raycast / Alfred replacement built with Swift, SwiftUI, and AppKit — with zero third-party dependencies.</p>
</div>

<p align="center">
  <img src="docs/assets/screenshot.png" alt="CmdBar Screenshot" />
</p>

## Highlights

- **Native & Lightweight**: Pure Swift, SwiftUI, and AppKit menu-bar app with
  zero third-party dependencies.
- **Keyboard-First**: Toggle anywhere with `⌘Space` (configurable), navigate
  every view from the keyboard, and auto-paste results directly into your
  previous app.
- **Modular**: Every command can be enabled/disabled individually and assigned
  its own global shortcut in **Settings** (`⌘,`).
- **Extensible**: Add custom executable scripts with JSON items, filters, forms,
  and menu bar items, or connect local/remote MCP servers to AI Chat.

## Installation

1. Download the latest signed and notarized **`CmdBar.zip`** from
   [GitHub Releases](https://github.com/ricoberger/CmdBar/releases/latest).
2. Unzip and move **`CmdBar.app`** to `/Applications`.
3. Launch CmdBar and press **`⌘Space`** (or configure your preferred shortcut in
   **Settings → General**).

> **Requirements:** macOS 26.0 or later.

## Commands

| Command                                                             | Summary                                                                                                                                                                                                                                                                                                                                  |
| ------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [**AI & MCP**](docs/commands/ai.md)                                 | Native AI chat (Apple Intelligence, OpenAI, Anthropic, Gemini, OpenRouter, custom endpoints), file & image attachments, Quick Actions, chat history, built-in CmdBar tools, and MCP tool calling                                                                                                                                         |
| [**Apps**](docs/commands/apps.md)                                   | Fuzzy search and launch installed applications, plus AppCleaner-style `⌘⌫` uninstall                                                                                                                                                                                                                                                     |
| [**Calculator & Converter**](docs/commands/calculator-converter.md) | Inline root-search math, physical/digital units, ECB currencies, world clock, date durations, and Unix timestamps                                                                                                                                                                                                                        |
| [**Calendar**](docs/commands/calendar.md)                           | View upcoming Apple Calendar events, join meeting links, and create events (`⌘N`)                                                                                                                                                                                                                                                        |
| [**Clipboard**](docs/commands/clipboard.md)                         | SQLite clipboard history for text and files with privacy filtering and auto-paste                                                                                                                                                                                                                                                        |
| [**Contacts**](docs/commands/contacts.md)                           | Search macOS Contacts with split-pane card preview, keyboard field drill-down (`↩` copy/auto-paste, `⌘↩` `mailto:`/`tel:`/Maps/URL), and opt-in AI Built-in Tools                                                                                                                                                                        |
| [**Developer Tools**](docs/commands/developer-tools.md)             | Cryptographically secure generators (String, PIN, UUID, Hex, Lorem Ipsum), converters & testers (Case, Color, Cron, Regex, Timestamp), unified Hash (MD5/SHA-1/256/384/512, HMAC, compare, file hash), QR Code Generator, String Inspector, and dual-pane text transforms (Base64, HTML, URL, JWT Decode) with `AXSelectedText` pre-fill |
| [**Dictation**](docs/commands/dictation.md)                         | On-device speech-to-text (`SpeechAnalyzer`) with live waveform, language switching, and clipboard-safe auto-paste                                                                                                                                                                                                                        |
| [**Emoji**](docs/commands/emoji.md)                                 | 8-column Unicode 16.0 emoji picker with frecency ranking and configurable skin tone                                                                                                                                                                                                                                                      |
| [**Files**](docs/commands/files.md)                                 | fzf-style full-path fuzzy finder across configurable folders with exclusion patterns                                                                                                                                                                                                                                                     |
| [**Mail**](docs/commands/mail.md)                                   | Search Apple Mail across Inbox and folders, toggle read/unread, move to Trash, compose drafts (`⌘N`), and optional menu bar unread badge                                                                                                                                                                                                 |
| [**Maps**](docs/commands/maps.md)                                   | Native Apple `MapKit` place search and A→B directions/ETA (**Driving**, **Walking**, **Transit**, **Cycling**) with inline map previews, optional current location, and AI Built-in Tools                                                                                                                                                |
| [**Menu Bar**](docs/commands/menu-bar.md)                           | Fuzzy search and trigger menu bar items of the frontmost app                                                                                                                                                                                                                                                                             |
| [**Music**](docs/commands/music.md)                                 | Browse Apple Music playlists, songs, albums, and artists and start playback in the background                                                                                                                                                                                                                                            |
| [**Notes**](docs/commands/notes.md)                                 | Search Apple Notes by folder and create new notes (`⌘N`)                                                                                                                                                                                                                                                                                 |
| [**Podcasts**](docs/commands/podcasts.md)                           | Browse followed Apple Podcasts shows and episodes and open them directly in Podcasts                                                                                                                                                                                                                                                     |
| [**Quicklinks**](docs/commands/quicklinks.md)                       | Static & parameterized URLs, app deep links, folders, inline `<alias> <arg>` triggers, and search fallbacks                                                                                                                                                                                                                              |
| [**Reminders**](docs/commands/reminders.md)                         | View, filter, complete, delete, and create Apple Reminders (`⌘N`)                                                                                                                                                                                                                                                                        |
| [**Safari**](docs/commands/safari.md)                               | Search and open Safari tabs, bookmarks, Reading List items, and browsing history                                                                                                                                                                                                                                                         |
| [**Scripts**](docs/commands/scripts.md)                             | Run custom executable scripts returning JSON items, filters, forms (`⌘N`), and optional menu bar items                                                                                                                                                                                                                                   |
| [**Stocks**](docs/commands/stocks.md)                               | Watchlist quotes, interactive chart ranges (`1D`–`ALL`), and live ticker search                                                                                                                                                                                                                                                          |
| [**System**](docs/commands/system.md)                               | macOS power, Keep Awake (caffeinate), Processes (quit/force quit), Extract Text (OCR), display, media, Finder, System Settings panes, paired Bluetooth devices, and CoreAudio input/output switchers                                                                                                                                     |
| [**Timer**](docs/commands/timer.md)                                 | Countdown timers (`5m`, `1h 30m`, `5m Tea`) with menu bar display and notifications                                                                                                                                                                                                                                                      |
| [**Translator**](docs/commands/translator.md)                       | On-device dual-pane translator powered by Apple Translation with smart bilingual flipping                                                                                                                                                                                                                                                |
| [**Weather**](docs/commands/weather.md)                             | Current conditions, 24-hour hourly, and 7-day forecasts powered by Open-Meteo with saved cities, optional current location, menu bar item, and AI Built-in Tools                                                                                                                                                                         |
| [**Windows**](docs/commands/windows.md)                             | Window snapping layouts (halves, quarters, thirds, center, maximize, multi-display) and open window switcher                                                                                                                                                                                                                             |

## Documentation

- [**Documentation Index**](docs/README.md) — Overview of all guides and command
  references
- [**Keyboard Shortcuts & General Settings**](docs/keyboard-shortcuts.md) —
  Navigation, auto-paste, display placement, and settings export/import
- [**Permissions**](docs/permissions.md) — Optional macOS permissions and TCC
  troubleshooting
- [**Development**](docs/development.md) — Building, testing, and SourceKit-LSP
  setup
