# CmdBar

**CmdBar** is a lightweight, native macOS Spotlight / Raycast / Alfred
replacement built with Swift, SwiftUI, and AppKit — with zero third-party
dependencies.

![CmdBar](.github/assets/screenshot.png)

## Features

- **Unified Search & Navigation**: Floating panel toggled via a configurable
  global shortcut (default `⌘Space`), with hierarchical sub-views (`⎋` navigates
  back one level), context-aware footer hints, and full keyboard navigation
  (`↑`/`↓`, `⌃N`/`⌃P`, `↩`, `⌘↩`, `⌘⌫`/`⌃⌫`, `⌘R`, `⌘,`, `⎋`)
- **Apps**: Fuzzy search and launch installed applications from configurable
  search paths, with an optional direct toggle shortcut, manual index refresh,
  and AppCleaner-style `⌘⌫` uninstall (lists the `.app` and related
  `~/Library/…` files with sizes and checkboxes before moving them to Trash)
- **Calendar**: View and search upcoming Apple Calendar events via `EventKit`
  with an inline range dropdown in the search bar (**Today**, **Tomorrow**,
  **Next 7 Days**, **Next 14 Days**, **Next 30 Days**; press `⇥` / `⇧⇥` to cycle
  ranges), `↩` Open in Calendar, `⌘↩` Join Meeting (for events with a meeting
  link), `⌘N` to create a new event in-panel, an optional icon-only menu bar
  item with upcoming events dropdown, and an optional direct toggle shortcut in
  **Settings → Calendar**
- **Files**: fzf-style full-path fuzzy finder for files and folders (including
  hidden files) across configurable directories (default: Documents, Downloads,
  Desktop, iCloud Drive) with configurable exclusions (`.git`, `.DS_Store`,
  `node_modules`, `dist`, `build`, `target`, `.dart_tool`, `.venv`, etc.),
  stale-while-revalidate background indexing, `↩` Open / `⌘↩` Reveal in Finder,
  and an optional direct toggle shortcut
- **Generator**: Cryptographically secure random string, PIN, UUID v4, hex, and
  Lorem Ipsum (by word count) generator (`SecRandomCopyBytes` with rejection
  sampling), configurable default lengths/word count and character sets, inline
  numeric length/word-count override, and `⌘R` regeneration
- **Menu Bar**: Fuzzy search and trigger enabled menu bar items of the frontmost
  app via Accessibility (`AXUIElement`), matching both item titles and full menu
  paths, showing native keyboard shortcuts (`⌘⇧N`) as badges, with `↩` Run,
  `⌘R` Refresh, and an optional direct toggle shortcut in **Settings → Menu
  Bar**
- **Notes**: Search Apple Notes via read-only `SQLite3` (`NoteStore.sqlite`,
  requires Full Disk Access) with an inline folder dropdown (`⇥` / `⇧⇥` to cycle
  folders), `↩` Open in Notes (`applenotes://`), `⌘N` to create a new note
  in-panel via AppleScript, and an optional direct toggle shortcut in
  **Settings → Notes**
- **Reminders**: View, complete, delete, and create Apple Reminders via
  `EventKit` with an inline filter dropdown in the search bar (**All**,
  **Today**, **Scheduled**, **Completed**; press `⇥` / `⇧⇥` to cycle filters),
  list-colored icons, `↩` Open in Reminders, `⌘↩` Complete/Uncomplete, `⌘⌫`
  Delete, `⌘N` to create a new reminder in-panel, an optional icon-only menu bar
  item, and an optional direct toggle shortcut in **Settings → Reminders**
- **Clipboard**: SQLite-backed history of copied text and file URLs with
  configurable retention (default 30 days), deduplication, privacy filtering for
  concealed/transient pasteboard entries, `⌘⌫` deletion, and an optional direct
  toggle shortcut
- **Dictation**: On-device speech-to-text powered by Apple's native
  `SpeechAnalyzer` / `SpeechTranscriber` and `AssetInventory` with a full-width
  live audio waveform and streaming transcript preview inside CmdBar, optional
  direct toggle shortcut, selectable microphone, automatic output muting while
  recording, **Default** and **Quick Switch** languages (`⇥` / `⇧⇥` to cycle,
  `⌘R` to restart), `↩` to auto-paste while preserving your previous clipboard
  (`⌘↩` copy only), and on-demand speech model downloads in **Settings →
  Dictation**
- **Windows**: Snap and resize windows (maximize, center with configurable
  width/height percentage, halves with optional `½ → ⅓ → ⅔` repeat-press
  cycling, quarters, horizontal/vertical thirds and two-thirds, and move to
  next/previous display) with optional per-layout global shortcuts, plus
  **Window: Switch** to search and focus open windows
- **Safari**: Search and focus open Safari tabs (**Safari: Tabs**) and search
  and open bookmarks (**Safari: Bookmarks**) and Reading List items (**Safari:
  Reading List**) from `~/Library/Safari/Bookmarks.plist`, each with an optional
  direct toggle shortcut
- **Timer**: Built-in countdown timers (`5m`, `1h 30m`, `90s`, `5m Tea`, or
  quick presets) with a live countdown in the menu bar, pause/resume/cancel
  controls in CmdBar, an optional direct toggle shortcut, and a macOS
  notification + sound when finished
- **Translator**: On-device dual-pane translator powered by Apple's native
  `Translation` framework with `NaturalLanguage` auto-detection and bilingual
  smart target flipping (configurable Default and Fallback target languages),
  optional auto-fill of selected text from the frontmost app, `⇥` / `⇧⇥` to
  cycle configured Quick Switch languages, `⌘S` to swap languages, `↩` to
  copy/auto-paste (`⌘↩` copy only, `⇧↩` newline), and an optional direct toggle
  shortcut in **Settings → Translator**
- **Quicklinks**: Unlimited static and parameterized URL, app deep-link
  (`obsidian://`, `slack://`, `vscode://`), and local file/folder
  (`~/Projects`) shortcuts with single named `{name}` placeholders (`gh
  {query}`, `jira {ticket}`), inline `<alias> <arg>` root-search triggers,
  fuzzy title/alias search, ordered root-search fallbacks (defaulting to
  **Google** and **GitHub**), `↩` Open / `⌘↩` Copy URL or Reveal in Finder,
  per-Quicklink global shortcuts, and presets in **Settings → Quicklinks**
- **Emoji**: Fuzzy search across 1,800+ standard Unicode emojis by name,
  category, keywords, or `:shortcode:`, with recently used emojis pinned at the
  top, configurable default skin tone, auto-paste support (`↩` / `⌘↩`), and an
  optional direct toggle shortcut
- **Scripts**: Run custom executable scripts from `~/.config/cmdbar/scripts/`
  (configurable in **Settings → Scripts**) that return JSON items for instant
  local fuzzy search, with `↩` primary and `⌘↩` secondary actions (`open`,
  `copy`, `run`), `⌘R` refresh (`CMDBAR_REFRESH=1`), root search discovery, and
  optional per-script global shortcuts
- **System**: Native macOS system commands (**Lock Screen**, **Sleep**,
  **Start Screen Saver**, **Toggle Dark Mode**, **Toggle Mute**,
  **Eject All Disks**, plus confirmed **Empty Trash**, **Log Out**, **Restart**,
  and **Shut Down**) and interactive **Audio Output** / **Audio Input** device
  switchers, searchable directly from root search with optional direct toggle
  shortcuts in **Settings → System**
- **Calculator**: Inline math evaluator in root search supporting arithmetic
  (`+`, `-`, `*`/`×`, `/`/`÷`, `^`), parentheses, implicit multiplication,
  percentages (`15% of 200`, `200 * 15%`), constants (`pi`/`π`, `e`), and
  functions (`sqrt`, `abs`, `round`, `floor`, `ceil`, `sin`, `cos`, `tan`,
  `log`, `ln`)
- **Converter**: Inline unit, currency, world clock, date duration, and Unix
  timestamp / datetime converter in root search — convert physical and digital
  units (`1m in cm`, `72f to c`, `100Mb to MB`, `1 GiB to MiB`, `30 mpg to
  L/100km`) across length, mass, temperature, area, volume, speed, duration,
  data, energy, power, pressure, angle, frequency, and fuel efficiency; convert
  currencies (`100 usd to eur`, `$50 in gbp`, `€20 -> jpy`) using lazily cached
  ECB rates from Frankfurter; check world times and convert timezones (`time in
  tokyo`, `time in usa`, `3pm nyc in berlin`, `15:00 in tokyo`); calculate date
  durations (`time until 2026-12-31`, `days until christmas`, `time since
  2020-01-01`); or convert Unix timestamps and ISO datetimes (`1700000000`,
  `2026-04-12T14:30:00Z`, `epoch`, `now to ms`, `0 to utc`)
- **Auto-paste on Enter**: Enabled by default (configurable in **Settings →
  General**) to automatically send `⌘V` into the previously focused app for
  Clipboard, Dictation, Generator, Emoji, Calculator, Converter, and Translator
  results (`⌘↩` always copies only)
- **Native macOS Settings**: System Settings-style sidebar window (`⌘,`) for
  configuring shortcuts, permissions, app paths, generator defaults, clipboard
  retention, and window layouts

## Custom Scripts

CmdBar automatically discovers any executable file (`chmod +x`) in your scripts
folder (default `~/.config/cmdbar/scripts/`, configurable under **Settings →
Scripts**). Discovered scripts appear under **Scripts**, are directly searchable
from root search, and can each be assigned an optional global shortcut.

### Header Metadata

Add optional `@cmdbar.*` comments near the top of a script (`#` or `//` comments
within the first 40 lines):

```bash
#!/usr/bin/env bash
# @cmdbar.title Pull Requests
# @cmdbar.subtitle Open GitHub pull requests
# @cmdbar.icon arrow.triangle.pull
# @cmdbar.keywords prs, github, reviews
```

| Header             | Default      | Description                                                                                 |
| ------------------ | ------------ | ------------------------------------------------------------------------------------------- |
| `@cmdbar.title`    | File name    | Display name in CmdBar and Settings                                                         |
| `@cmdbar.subtitle` | Script path  | Subtitle shown under **Scripts** and in root search                                         |
| `@cmdbar.icon`     | `terminal`   | SF Symbol name                                                                              |
| `@cmdbar.keywords` | _(none)_     | Comma-separated hidden search terms matched in root search                                  |
| `@cmdbar.menubar`  | `false`     | Set to `true` to show the script's icon in the menu bar (runs on click) |

### JSON Output Format

When selected, CmdBar runs the script using your login+interactive shell
environment (so `PATH` and exported variables from your shell profile are
available) and expects a JSON object on `stdout`. Pressing `⌘R` re-runs the
script with `CMDBAR_REFRESH=1` set in the environment. When `filters` are
provided, CmdBar displays a filter dropdown in the search bar (`⇥` / `⇧⇥`
cycles options).

```json
{
  "filters": [
    { "id": "all", "title": "All", "all": true },
    { "id": "open", "title": "Open" },
    { "id": "draft", "title": "Draft" }
  ],
  "filterMode": "client",
  "selectedFilter": "all",
  "items": [
    {
      "id": "pr:owner/repo#42",
      "title": "#42 Add custom script support",
      "subtitle": "owner/repo · octocat · 2h",
      "icon": "arrow.triangle.pull",
      "iconColor": "green",
      "badge": "Open",
      "filter": "open",
      "keywords": ["pr", "github", "owner/repo"],
      "action": {
        "type": "open",
        "label": "Open in Browser",
        "target": "https://github.com/owner/repo/pull/42"
      },
      "secondaryAction": {
        "type": "copy",
        "label": "Copy URL",
        "text": "https://github.com/owner/repo/pull/42"
      }
    }
  ]
}
```

#### Top-Level Fields

| Field            | Required | Description                                                                                                          |
| ---------------- | -------- | -------------------------------------------------------------------------------------------------------------------- |
| `items`          | Yes      | Array of result items                                                                                                |
| `filters`        | No       | Optional array of `{ "id": "...", "title": "...", "all": false }` options shown as a search-bar dropdown (`⇥`/`⇧⇥`) |
| `filterMode`     | No       | `"client"` (default, filters `items` locally) or `"script"` (re-runs script with `CMDBAR_FILTER=<id>` on change)     |
| `selectedFilter` | No       | Initial filter `id` to select (defaults to the first entry in `filters`)                                             |
| `form`           | No       | Optional `⌘N` form definition (`{ "title", "submitLabel", "command": [...], "fields": [...] }`)                      |

#### Item Fields

| Field             | Required | Description                                                                     |
| ----------------- | -------- | ------------------------------------------------------------------------------- |
| `title`           | Yes      | Primary row text                                                                |
| `id`              | No       | Stable unique identifier (defaults to index + title)                            |
| `subtitle`        | No       | Secondary row text                                                              |
| `icon`            | No       | SF Symbol name (defaults to the script's `@cmdbar.icon`)                        |
| `iconColor`       | No       | Icon tint: `red`, `orange`, `yellow`, `green`, `blue`, `purple`, or `gray`      |
| `badge`           | No       | Right-hand pill label (defaults to `Script`)                                    |
| `filter`          | No       | Single filter `id` matched in `"client"` `filterMode`                           |
| `filters`         | No       | Array of filter `id`s matched in `"client"` `filterMode`                        |
| `keywords`        | No       | Array of hidden search terms matched alongside `title`, `subtitle`, and `badge` |
| `action`          | No       | Primary action triggered on `↩`                                                 |
| `secondaryAction` | No       | Secondary action triggered on `⌘↩`                                              |

#### Action Types

Each `action` / `secondaryAction` object has a `type`, an optional `label` shown
in the footer bar, and a type-specific payload:

- **`open`**: Opens a URL or local file path via macOS
  (`{ "type": "open", "target": "https://...", "label": "Open" }`)
- **`copy`**: Copies text to the clipboard (respects **Auto-paste on Enter**;
  `{ "type": "copy", "text": "...", "label": "Copy" }`)
- **`run`**: Runs an argv array asynchronously in the background
  (`{ "type": "run", "command": ["cmd", "arg1"], "label": "Run" }`)

#### Form (`⌘N`)

When a script includes a `form` object with a non-empty `command` and `fields`,
pressing `⌘N` opens an in-panel form (`⌘↩` submits, `⎋` cancels). CmdBar pipes
a JSON object `{ "<field.id>": <value>, ... }` to `form.command` on `stdin`;
exit `0` closes the form and reloads the script list, while a non-zero exit
keeps the form open and displays `stderr` inline.

| Field         | Required | Description                                                               |
| ------------- | -------- | ------------------------------------------------------------------------- |
| `command`     | Yes      | Argv array executed on `⌘↩` with the form values as JSON on `stdin`       |
| `fields`      | Yes      | Non-empty array of form field objects                                     |
| `title`       | No       | Breadcrumb and header title (defaults to `"New <Script Title>"`)          |
| `submitLabel` | No       | Footer label for `⌘↩` (defaults to `"Create"`)                            |

#### Form Fields

| Field          | Required | Description                                                                                             |
| -------------- | -------- | ------------------------------------------------------------------------------------------------------- |
| `id`           | Yes      | Unique key used in the submitted JSON payload                                                           |
| `type`         | Yes      | Field control: `text`, `textarea`, `select`, `toggle`, or `datetime` (submitted as ISO 8601)            |
| `label`        | No       | Row label shown to the left of the control (defaults to `id`)                                           |
| `placeholder`  | No       | Placeholder text for `text` / `textarea`, or checkbox label for `toggle`                                |
| `defaultValue` | No       | Initial value (`boolean` for `toggle`, `string` for `text` / `textarea` / `select` / ISO 8601 `datetime`) |
| `options`      | No       | Array of `{ "id": "...", "title": "..." }` choices for `select` fields                                  |

## Permissions

CmdBar is a non-sandboxed menu-bar app and uses the following macOS permissions
(manageable under **Settings → General → Permissions**):

- **Accessibility**: Required for window positioning/sizing, open window search,
  searching and triggering app menu bar items, synthetic `⌘V` auto-paste, and
  reading selected text for Translator auto-fill.
- **Automation (Safari)**: Prompted automatically when listing or focusing open
  Safari tabs.
- **Full Disk Access**: Required to read Safari bookmarks from
  `~/Library/Safari/Bookmarks.plist`.
- **Microphone & Speech Recognition**: Required for on-device **Dictation**
  (requested only when starting Dictation or clicking Grant in **Settings →
  General → Permissions**).

## Development

```bash
# Build (Debug, macOS)
xcodebuild build -project CmdBar.xcodeproj -scheme CmdBar -configuration Debug

# Build (Release)
xcodebuild archive -project CmdBar.xcodeproj -scheme CmdBar -configuration Release -archivePath build/CmdBar.xcarchive
```

```bash
# Run all tests
xcodebuild test -project CmdBar.xcodeproj -scheme CmdBar -destination 'platform=macOS'

# Unit tests only (Swift Testing)
xcodebuild test -project CmdBar.xcodeproj -scheme CmdBar -destination 'platform=macOS' -only-testing:CmdBarTests

# UI tests only (XCTest)
xcodebuild test -project CmdBar.xcodeproj -scheme CmdBar -destination 'platform=macOS' -only-testing:CmdBarUITests
```

### SourceKit-LSP / `buildServer.json`

To make SourceKit-LSP work properly with the Xcode project, a `buildServer.json`
file must be generated at the project root using
[`xcode-build-server`](https://github.com/SolaWing/xcode-build-server)
(installable via Homebrew: `brew install xcode-build-server`).

```bash
rm -rf .bundle
xcodebuild build -project CmdBar.xcodeproj -scheme CmdBar -configuration Debug -resultBundlePath .bundle
xcode-build-server config -project CmdBar.xcodeproj -scheme CmdBar
```

### Permissions not recognized after switching between Xcode and release builds

Xcode debug builds (`Apple Development`) and release builds
(`Developer ID Application`) share the same bundle identifier
(`de.ricoberger.CmdBar`) but use different signing identities. macOS binds
Accessibility, Full Disk Access, and Automation grants to the app's code
signature, so System Settings may show **CmdBar** enabled while the newly
installed build is still denied access.

Toggling the switches off and on is not enough — either remove **CmdBar** with
the `−` button in **System Settings → Privacy & Security** and re-add
`/Applications/CmdBar.app`, or reset all TCC entries and relaunch:

```bash
tccutil reset All de.ricoberger.CmdBar
```

Note that macOS never prompts or auto-adds apps for **Full Disk Access** — after
resetting, drag the CmdBar app icon shown next to **Full Disk Access** in
**Settings → General → Permissions** directly into **System Settings → Privacy &
Security → Full Disk Access** (or click `+` and select the running `CmdBar.app`
bundle).
