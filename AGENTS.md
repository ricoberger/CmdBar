# AGENTS.md

## Project Overview

**CmdBar** is a lightweight, native macOS Spotlight / Raycast / Alfred
replacement built with Swift, SwiftUI, and AppKit (zero third-party
dependencies).

Core features:

- **Root Navigation & Unified Search**: Floating `NSPanel` toggled via a global
  hotkey (default `⌘Space`). Opening with an empty query shows only the enabled
  root commands in alphabetical order with **Settings** last (**AI**, **Apps**,
  **Calendar**, **Clipboard**, **Contacts**, **Developer Tools**, **Dictation**,
  **Emoji**, **Files**, **Mail**, **Maps**, **Menu Bar**, **Music**, **Notes**,
  **Podcasts**, **Quicklinks**, **Reminders**, **Safari**, **Scripts**,
  **Stocks**, **System**, **Timer**, **Translator**, **Weather**, **Windows**,
  **Settings**), plus any active timers or available update at the top.
  Searching from root searches enabled root commands, subcommands, custom script
  sources, quicklinks (including inline `<alias> <arg>` triggers), apps, window
  layouts, and inline calculator/converter expressions (with **Ask AI** and
  fallback-enabled **Quicklinks** when nothing matches locally) while excluding
  individual files, clipboard entries, open windows, menu bar items, emojis, and
  Safari tabs/bookmarks. Pressing `⎋` inside a sub-view navigates back one
  level; `⌫` only deletes text.
- **AI & MCP**: Native AI Chat, Quick Actions, and SQLite chat history
  (`Features/AI/`, `~/Library/Application Support/CmdBar/ai-chats.sqlite`)
  supporting on-device **Apple Intelligence** (`FoundationModels`) and HTTP API
  models (**OpenAI**, **Anthropic**, **Google Gemini**, **OpenRouter**, and
  custom OpenAI-compatible endpoints) with API keys stored in the macOS Keychain
  (`com.ricoberger.CmdBar.ai-api-keys`). Includes **AI: New Chat**, **AI:
  History**, built-in & custom **Quick Actions** (**Fix Grammar**, **Rewrite**,
  **Summarize** with optional `AXSelectedText` pre-fill and per-action hotkeys),
  optional root-search **Ask AI** fallback, **AI Chat file & image attachments**
  (`AIAttachmentProcessor.swift`, supporting up to 5 attachments per message via
  `⌘O` file picker, `⌘V` paste of Finder files/screenshots, and drag & drop:
  local text/code/RTF/PDF extraction via `PDFKit` and auto-downscaled base64
  images for HTTP models, persisted in `message_attachments` in
  `ai-chats.sqlite`, with Apple Intelligence image guard), opt-in **Built-in
  Tools** (`AIBuiltInTools.swift`) exposing Calendar, Clipboard, Contacts,
  Files, Mail, Maps, Notes, Reminders, Safari, Scripts (`@cmdbar.ai`-aware),
  Stocks, Timer, and Weather to HTTP chat models (gated off by default via
  per-feature toggles, `disabledRootCommands`, and a global **Allow write
  actions** toggle in **Settings → AI → Built-in Tools**, round-tripped in
  `SettingsSnapshot`), and a zero-dependency **Model Context Protocol (MCP)**
  client (`MCPModels.swift`, `MCPTransport.swift`, `MCPClient.swift`) offering
  enabled local `stdio` and remote Streamable HTTP MCP servers to HTTP chat
  turns (bounded 10-round in-turn tool-calling loop, Gemini `extra_content`
  thought signature preservation, 10-minute idle `stdio` shutdown, 32 KB
  UTF-8-safe output truncation, Keychain secret storage under
  `com.ricoberger.CmdBar.mcp-secrets` excluded from `SettingsSnapshot`, and
  compact non-interactive tool rows persisted in `message_tools`).
- **Apps**: Scans configurable application directories (defaulting to
  `/Applications`, `/System/Applications`, `/System/Applications/Utilities`,
  `/System/Library/CoreServices/Applications`, and `~/Applications`), with
  optional direct global shortcut and index refresh in **Settings → Apps**, plus
  AppCleaner-style `⌘⌫` uninstall (in-panel checklist of the `.app` and matching
  `~/Library/…` files moved to Trash via `NSWorkspace.shared.recycle`, disabled
  for `/System/` apps).
- **Calendar**: `EventKit`-backed upcoming events viewer and quick-creator
  (`Calendar.swift`) with an inline search-bar range dropdown (**Today**,
  **Tomorrow**, **Next 7 Days**, **Next 14 Days**, **Next 30 Days**; `⇥` / `⇧⇥`
  cycles ranges), `↩` Open in Calendar, `⌘↩` Join Meeting, `⌘N` in-panel New
  Event form, `com.apple.security.personal-information.calendars` entitlement,
  and Calendar permission row in **Settings → General → Permissions**.
- **Contacts**: Native `Contacts`-framework read-only contact browser and search
  (`Contacts.swift`, `ContactsLauncherViews.swift`) with `⌘Y`-toggleable
  split-pane contact card preview (`↩` drill into `Contacts: <Name>` fields,
  `⌘↩` Open in Contacts via `addressbook://`), keyboard-navigable field rows
  (`↩` Copy / Auto-paste, `⌘↩` `mailto:`/`tel:`/Maps/browser or Copy fallback,
  `⎋` back), punctuation-insensitive phone search, automatic
  `CNContactStoreDidChange` sync, opt-in read-only AI Built-in Tools
  (`search_contacts`, `get_contact`),
  `com.apple.security.personal-information.addressbook` entitlement, `Contacts`
  permission row in **Settings → General → Permissions**, and **Settings →
  Contacts** (**Enable Contacts**, **Toggle Contacts** shortcut).
- **Files**: fzf-style full-path fuzzy finder for files and folders (including
  hidden files) across configurable directories (defaulting to `~/Documents`,
  `~/Downloads`, `~/Desktop`, and iCloud Drive) with configurable exclusions
  (defaulting to common VCS, macOS, IDE, build, cache, and dependency patterns
  such as `.git`, `.DS_Store`, `.idea`, `.vscode`, `node_modules`, `dist`,
  `build`, `bin`, `target`, `.build`, `.dart_tool`, `.venv`, `vendor`,
  `.terraform`, `*.log`, etc.). Uses stale-while-revalidate background indexing
  (shows cached results immediately while refreshing in the background on
  entry), `↩` Open / `⌘↩` Reveal in Finder, and optional direct global shortcut
  in **Settings → Files**.
- **Developer Tools**: Umbrella container (`Features/DeveloperTools/`) combining
  cryptographically secure generators (`Generator.swift`, `SecRandomCopyBytes`
  with rejection sampling: **Generate String**, **Generate PIN**, **Generate
  UUID**, **Generate Hex**, **Lorem Ipsum**; live numeric length override for
  String/PIN/Hex `1–256` and Lorem Ipsum `1–650`, session-only **Options**
  popover for String character sets/filters, and UUID v4/v7 switching via `⇥` /
  `⇧⇥` or search-bar menu), a multi-format **Timestamp Converter**
  (`TimestampConverter.swift`: Local, ISO 8601 UTC/Local, Unix s/ms/µs/ns, RFC
  2822, Relative; opens to `now`, refreshes on `⌘R`, pre-fills valid
  `AXSelectedText`), a `crontab.guru`-style **Cron Parser** (`CronParser.swift`:
  standard 5-field Vixie/POSIX cron + `@` macros, human description, 5-field
  breakdown with per-field errors, next 5 runs in Local/UTC via `⇥` / `⇧⇥`,
  clickable presets + syntax reference when empty, valid `AXSelectedText`
  pre-fill, `↩` Paste / `⌘↩` Copy expression), a Rubular-style **Regex Tester**
  (`RegexTester.swift`: `NSRegularExpression` live match highlighting, numbered
  & `(?<name>…)` named capture groups, session-only **Flags** popover for
  `i`/`m`/`s`/`x`, quick reference when empty, `⇥` field focus toggle,
  `AXSelectedText` pre-fill into Test String, `↩` Paste / `⌘↩` Copy pattern), a
  **Color Converter** (`ColorConverter.swift`:
  HEX/RGB/HSL/HSB/OKLCH/CMYK/SwiftUI
  - 148 CSS named colors, live swatch banner with WCAG 2.1 contrast ratios vs.
    White/Black, native `NSColorSampler` screen eyedropper via `⌘P`, validated
    `AXSelectedText` pre-fill), a **Case Converter** (`CaseConverter.swift`:
    `camelCase`, `PascalCase`, `snake_case`, `SCREAMING_SNAKE_CASE`,
    `kebab-case`, `Train-Case`, `dot.case`, `path/case`, `Title Case`,
    `Title Case (APA)`, `Sentence case`, `UPPERCASE`, `lowercase`, acronym- and
    Unicode-aware tokenizer, `AXSelectedText` pre-fill up to 500 chars), a
    unified **Hash** tool (`HashGenerator.swift`, `CryptoKit`: simultaneous
    **MD5**, **SHA-1**, **SHA-256**, **SHA-384**, and **SHA-512**, optional
    **HMAC** key, live case-insensitive **Compare Hash** matching, and streaming
    chunked file hashing via `⌘O` or drag & drop with `⌘⌫` to clear), a **QR
    Code Generator** (`QRCodeGenerator.swift`, `CoreImage` `CIQRCodeGenerator`:
    live crisp preview, `L`/`M`/`Q`/`H` error correction via `⇥` / `⇧⇥` or
    search-bar menu, `↩` Save PNG… via `NSSavePanel`, `⌘↩` Copy PNG image to
    clipboard without auto-paste), a **String Inspector**
    (`StringInspector.swift`: dual-pane character/scalar, word, line,
    UTF-8/UTF-16 byte, line-ending, ASCII/Unicode, and Shannon entropy
    analyzer), and dual-pane text transforms (`Transform.swift`, `Foundation`:
    **Base64 Encode / Decode**, **HTML Encode / Decode**, **URL Encode /
    Decode**, **JWT Decode**; Encode/Decode via `⇥` / `⇧⇥`, tolerant standard +
    Base64URL + unpadded decode, single-pass HTML named/numeric entity decode,
    RFC 3986 component URL encode, JWT `Bearer ` stripping + sorted pretty
    JSON + `exp` caption, `↩` Paste / `⌘↩` Copy / `⇧↩` Newline). Configurable in
    **Settings → Developer Tools** (optional global shortcut, `AXSelectedText`
    auto-fill, default generator lengths, and random string character sets).
- **Mail**: Read-only SQLite Apple Mail integration (`Mail.swift`) querying
  `~/Library/Mail/V*/MailData/Envelope Index` (via Full Disk Access) with inline
  filter dropdown (**Inbox**, **Unread**, **Flagged**, **Sent**, **All Mail**
  excluding Trash/Junk; `⇥` / `⇧⇥` cycles filters), direct SQLite search across
  all folders, `↩` Open in Mail (`message://`), `⌘↩` Toggle Read/Unread, `⌘⌫`
  Move to Trash, `⌘N` in-panel Compose form opening a visible draft in Apple
  Mail, `⌘R` Refresh, optional unread Inbox menu bar item
  (`MailMenuBarController`), `.emlx` body extraction for opt-in AI Built-in
  Tools (`list_messages`, `get_message`, `create_draft`, `set_read_status`), and
  **Settings → Mail** (Enable Mail, Toggle Mail shortcut, Default Filter, Show
  in menu bar).
- **Maps**: Native Apple `MapKit` + optional `CoreLocation` place search and
  directions/ETA viewer (`Maps.swift`, `MapsLauncherViews.swift`) with an inline
  search-bar mode dropdown (**Places**, **Directions**; `⇥` / `⇧⇥` cycles
  modes), split-pane inline SwiftUI `Map` preview with place metadata (`↩` Open
  in Apple Maps, `⌘↩` Copy Address, `⌘D` Directions to Place), two-field
  Origin/Destination **Directions** with `MKLocalSearchCompleter` autocomplete
  (`↑`/`↓` navigate suggestions or switch fields, `⌘S` swap, `⌘1`–`⌘4` switch
  **Driving**, **Walking**, **Transit** via `calculateETA()`, and **Cycling**,
  selectable alternate routes and route polyline preview, `↩` Calculate / Open
  in Apple Maps, `⌘↩` Copy Summary), opt-in read-only AI Built-in Tools
  (`search_places`, `get_directions`, `get_current_location`), optional Location
  Services row in **Settings → General → Permissions**
  (`com.apple.security.personal-information.location`), and **Settings → Maps**
  (Enable Maps, Toggle Maps shortcut, Default View, Default Transport).
- **Menu Bar**: Indexes enabled leaf menu bar items of the frontmost app
  (`previousApp`) via Accessibility (`AXUIElement`) in `MenuBar.swift`
  (excluding Apple menu, separators, disabled items, and non-leaf submenu
  parents, guarded by max depth `4`, `1,500` items, and `1.5s` budget),
  fuzzy-searches item titles and full menu paths, displays native shortcuts
  (`AXMenuItemCmdChar`/`AXMenuItemCmdGlyph`/`AXMenuItemCmdModifiers`) as badges,
  activates `previousApp` and triggers `kAXPressAction` on `↩` (with path-rewalk
  fallback) and refreshes on `⌘R`, with an optional direct global shortcut in
  **Settings → Menu Bar**.
- **Music**: Apple Music library and playlist browser (`Music.swift`) backed by
  `iTunesLibrary.framework` (`ITLibrary`, read-only without launching Music.app)
  and `Music.app` AppleScript playback. Features an inline search-bar view
  dropdown (**Playlists**, **Songs**, **Albums**, **Artists**; `⇥` / `⇧⇥` cycles
  views), playlist/album/artist playback and drill-down (`↩` Play immediately in
  background, `⌘↩` Open tracks, `⎋` step back), track playback (`↩` Play in
  background), `⌘R` Refresh, and **Settings → Music** (Enable Music, Toggle
  Music shortcut, Default View).
- **Podcasts**: Read-only SQLite Apple Podcasts browser (`Podcasts.swift`)
  querying
  `~/Library/Group Containers/243LU875E5.groups.com.apple.podcasts/Documents/MTLibrary.sqlite`
  with an inline view dropdown (**Shows**, **Episodes**; `⇥` / `⇧⇥` cycles
  views), show open and drill-down (`↩` Open show in Podcasts, `⌘↩` Episodes,
  `⎋` step back), episode deep linking (`↩` Open in Apple Podcasts via
  `podcasts://`), `⌘R` Refresh, and **Settings → Podcasts** (Enable Podcasts,
  Toggle Podcasts shortcut, Default View).
- **Clipboard**: SQLite-backed
  (`~/Library/Application Support/CmdBar/clipboard.sqlite`), text and copied
  file URLs, 30-day default retention, deduplication, manual deletion (`⌘⌫`),
  auto-paste, and optional direct global shortcut in **Settings → Clipboard**.
- **Dictation**: On-device speech-to-text (`Dictation.swift`) powered by Apple's
  macOS 26+ `SpeechAnalyzer` / `SpeechTranscriber` and `AssetInventory`, using
  input-only `AVCaptureSession` + `AVCaptureAudioDataOutput` (to avoid
  `AVAudioEngine` duplex AUHAL format errors on Bluetooth A2DP ↔ HFP
  transitions) with a 5-minute safety cap, full-width live RMS waveform, elapsed
  timer, and streaming transcript inside `LauncherView`. Supports an optional
  direct toggle global shortcut, selectable microphone, optional output muting
  while recording (`DictationOutputMuter`, with a 2s unmute delay for Bluetooth
  HFP → A2DP recovery), Default & Quick Switch languages (`⇥` / `⇧⇥` to cycle,
  `⌘R` to restart), `↩` auto-paste that temporarily saves/restores the previous
  pasteboard (`ClipboardMonitor.pasteTextRestoringClipboard`,
  `trackInHistory: false`; `⌘↩` copy only),
  `com.apple.security.device.audio-input` entitlement, and Microphone + Speech
  Recognition permission rows in **Settings → General → Permissions**.
- **Windows**: Positioning/sizing layouts (halves with configurable `½ → ⅓ → ⅔`
  repeat-press cycling via `WindowActionMemory`, quarters, horizontal/vertical
  thirds, two-thirds, maximize, center with configurable width/height %
  defaulting to `75% × 75%`, plus move to next/previous display with smart tile
  re-application and proportional scaling), per-layout global shortcuts, and
  **Window: Switch** (open window search/focus via Accessibility `AXUIElement`,
  with its own optional global shortcut).
- **Safari**: **Safari: Tabs** (lists and focuses open Safari tabs via
  AppleScript / Automation), **Safari: Bookmarks**, **Safari: Reading List**
  (both read `~/Library/Safari/Bookmarks.plist` via Full Disk Access, with `↩`
  Open and `⌘↩` Copy), and **Safari: History** (read-only SQLite search across
  `~/Library/Safari/History.db` and Safari Profile databases under
  `~/Library/Containers/com.apple.Safari/Data/Library/Safari/Profiles/*/History.db`
  via Full Disk Access, with an inline **All Time** / **Today** / **Yesterday**
  / **Last 7 Days** / **Last 30 Days** range dropdown cycled via `⇥` / `⇧⇥`, `↩`
  Open, `⌘↩` Copy, and read-only `search_history` AI Built-in Tool), all with
  optional direct global shortcuts in **Settings → Safari**.
- **System**: Native macOS system commands (`SystemCommands.swift`: **Lock
  Screen**, **Sleep**, **Sleep Displays**, **Start Screen Saver**, **Toggle Dark
  Mode**, **Toggle Mute**, **Toggle Microphone Mute**, **Set Volume**, **Volume
  Up/Down**, **Play/Pause**, **Next/Previous Track**, **Toggle Bluetooth**,
  **Toggle Stage Manager**, **Show Desktop**, **Toggle Hidden Files**, **Hide
  Other Apps**, **Unhide All Apps**, **Dismiss Notifications**, **Open Trash**,
  **Eject All Disks**, plus confirmed **Empty Trash**, **Quit All Apps**, **Log
  Out**, **Restart**, and **Shut Down**), `CoreAudio`-backed **Audio Output** /
  **Audio Input** device switchers, **System: Settings** pane browser,
  `IOBluetooth`-backed **Bluetooth Devices** (paired device list with
  connect/disconnect, `IORegistry` battery readout,
  `com.apple.security.device.bluetooth` entitlement, and Bluetooth permission
  row in **Settings → General → Permissions**), `IOKit`-backed **Keep Awake**
  (`KeepAwakeManager` + automatic `KeepAwakeMenuBarController` while active,
  root overview row, presets + custom duration parsing, auto-stop on manual
  sleep, and optional menu bar + display-sleep toggles in **Settings →
  System**), **System: Processes** (all user processes via `/bin/ps` +
  `NSWorkspace`, inline **Memory** / **CPU** / **Name** sort dropdown cycling
  via `⇥` / `⇧⇥`, `↩` Quit, `⌘⌫` Force Quit, `⌘R` Refresh), and **System:
  Extract Text** (on-device `Vision` OCR with `⌘P` interactive `screencapture`,
  `⌘O` image file picker, drag & drop, baseline line grouping, editable review
  view, and `↩` Paste / `⌘↩` Copy), all searchable directly from root search
  with optional direct global shortcuts in **Settings → System**.
- **Timer**: Built-in countdown timers (`5m`, `1h 30m`, `90s`, `1:30`, `5m Tea`,
  or quick presets) with a dedicated menu bar item (showing running or paused
  countdown with direct Pause/Resume and Cancel actions in its dropdown menu),
  active timer controls in both the **Timer** view and root overview (`↩`
  Pause/Resume, `⌘⌫` Cancel), optional direct global shortcut in **Settings →
  Timer**, and macOS notification + sound on completion.
- **Translator**: On-device Apple `Translation` framework dual-pane translator
  (`Translator.swift`) with `NaturalLanguage` auto-detection and bilingual smart
  fallback flipping (configurable Default & Fallback target languages), optional
  `AXSelectedText` pre-fill from the frontmost app, `↩` Copy & auto-paste / `⌘↩`
  Copy only / `⇧↩` Newline / `⇥` & `⇧⇥` cycle Quick Switch target languages /
  `⌘S` swap languages, optional direct global shortcut, and Quick Switch
  Languages (plus on-demand Language Pack downloads if any are uninstalled) in
  **Settings → Translator**.
- **Quicklinks**: Unlimited static and parameterized URL, app deep-link
  (`obsidian://`, `slack://`, `vscode://`), and local file/folder (`~/Projects`)
  shortcuts (`Quicklinks.swift`) with single named `{name}` placeholders and
  position-aware percent-encoding, inline `<alias> <arg>` root search triggers,
  fuzzy title/alias search, ordered root-search fallbacks (`isFallback`,
  defaulting to Google and GitHub), `↩` Open / `⌘↩` Copy URL or Reveal in
  Finder, per-Quicklink global hotkeys, and **Settings → Quicklinks** management
  with presets.
- **Emoji**: Bundled Unicode 16.0 emoji catalog (`CmdBar/Resources/emojis.json`,
  1,906 base emojis) rendered in an 8-column grid with `←`/`→`/`↑`/`↓`
  navigation, searchable by name, category, keywords, and `:shortcode:`, with
  frecency-ranked recent emojis pinned at the top (`UserDefaults`), configurable
  default skin tone in **Settings → Emoji**, auto-paste support
  (`trackInHistory: false`), and optional direct global shortcut.
- **Scripts**: Generic script source runner discovering executable files in a
  configurable folder (default `~/.config/cmdbar/scripts/`) with
  `# @cmdbar.{title,subtitle,icon,keywords,menubar,ai}` metadata headers.
  Resolves the user's login+interactive shell environment once lazily, runs
  scripts on open (and on `⌘R` with `CMDBAR_REFRESH=1`), filters JSON output
  locally via `FuzzyMatcher`, supports `open`/`copy`/`run` primary (`↩`) and
  secondary (`⌘↩`) actions, optional native menu bar items
  (`@cmdbar.menubar true`, running on click with dropdown items and
  `⌘`-alternate secondary actions), and per-script global shortcuts in
  **Settings → Scripts**.
- **Stocks**: Watchlist quotes and live ticker search (`Stocks.swift`) with
  configurable chart ranges (`1D`–`ALL`), disk-cached Yahoo Finance chart/search
  responses, `⌘S` in-panel watchlist toggle (in both list and detail views),
  watchlist management in **Settings → Stocks**, and an optional direct global
  shortcut.
- **Weather**: Current conditions, 24-hour hourly, and 7-day forecasts
  (`Weather.swift`, `WeatherDetailView.swift`) powered by Open-Meteo
  (`api.open-meteo.com` + `geocoding-api.open-meteo.com`) with 15-minute disk
  caching (`~/Library/Application Support/CmdBar/weather-cache.json`), optional
  `CoreLocation` Current Location row, saved cities (`⌘S` toggle in list and
  detail views), `↩` View Forecast / Open in Apple Weather
  (`https://weather.apple.com/?lat=…&long=…`), `⌘↩` Copy Summary, `⌘R` Refresh,
  optional menu bar item (`WeatherMenuBarController`, 30-minute refresh), opt-in
  read-only AI Built-in Tools (`get_weather`, `list_saved_locations`), and
  **Settings → Weather** (Enable Weather, Toggle Weather shortcut, Units
  `System`/`Metric`/`Imperial`, Show in menu bar, and Saved Locations).
- **Calculator**: Inline pure-Swift recursive-descent math parser in root search
  (`+`, `-`, `*`/`×`, `/`/`÷`, `^`, parentheses, implicit multiplication,
  percentages like `15% of 200` and `200 * 15%`, constants `pi`/`e`, and
  functions `sqrt`, `abs`, `round`, `floor`, `ceil`, `sin`, `cos`, `tan`, `log`,
  `ln`). Pressing `↩` copies and auto-pastes into the previous app when
  **Auto-paste on Enter** is enabled (`⌘↩` copies only).
- **Unit, Currency, Time & Epoch Converter**: Inline pure-Swift converter in
  root search (`Features/Converter/`) supporting explicit-target physical unit
  conversions (`<value><unit> to|in|as|-> <targetUnit>`, e.g. `1m in cm`,
  `72f to c`, `100Mb to MB`, `10 in to cm`) across Length, Mass, Temperature,
  Area, Volume, Speed, Duration, Data (SI decimal `KB`/`MB`/`GB` + IEC binary
  `KiB`/`MiB`/`GiB`, exact-case `b`/`B` and `Mb`/`MB`), Energy, Power, Pressure,
  Angle, Frequency, and Fuel Efficiency; currency conversions (`100 usd to eur`,
  `$50 in gbp`, `€20 -> jpy`) backed by lazily fetched & disk-cached Frankfurter
  ECB rates (`~/Library/Application Support/CmdBar/currency-rates.json`);
  offline world clock & 24h timezone conversions (`time in tokyo`,
  `time in usa`, `3pm nyc in berlin`, `15:00 in tokyo`); offline date durations
  (`time until 2026-12-31`, `days until christmas`, `time since 2020-01-01`);
  and Unix timestamp ↔ ISO datetime conversions (bare 10/13/16/19-digit
  timestamps → Local + UTC, bare ISO dates → Unix s + ms, bare `epoch`/`unix`,
  and explicit `to date|local|utc|iso|unix|ms` including `now`).
  Copies/auto-pastes on `↩` (`⌘↩` copies only).

## Repository Layout

```text
CmdBar/
├── AppIcon.icon/                   # App icon asset
├── CmdBar.entitlements             # com.apple.security.automation.apple-events (required for Hardened Runtime)
├── CmdBarApp.swift                 # AppDelegate, NSStatusItem, FloatingPanel lifecycle, key monitor, Settings window
├── Core/
│   ├── FuzzyMatcher.swift          # Deterministic fuzzy subsequence scorer
│   ├── GlobalHotkeyManager.swift   # Multi-hotkey Carbon RegisterEventHotKey manager
│   ├── SearchResult.swift          # RootCommand, ResultCategory, SearchResult, and GeneratorPreview models
│   ├── SettingsStore.swift         # @Observable UserDefaults-backed settings and HotkeyCombo
│   └── UpdateCheckService.swift    # GitHub release update checker
├── Features/
│   ├── AI/
│   │   ├── AIAttachmentProcessor.swift # Local text/RTF/PDFKit extraction, image downscaling & pasteboard loading
│   │   ├── AIBuiltInTools.swift        # Opt-in native CmdBar read/write tools for HTTP AI Chat
│   │   ├── AIChatHistoryStore.swift    # SQLite chat, message_tools & message_attachments persistence (ai-chats.sqlite)
│   │   ├── AIKeychain.swift            # macOS Keychain storage for HTTP API keys
│   │   ├── AIManager.swift             # Chat, Quick Actions, model selection & MCP orchestration
│   │   ├── AIModels.swift              # Provider, connection, message, quick action & URL policy models
│   │   ├── AIProviders.swift           # Apple Intelligence & HTTP streaming/tool-calling providers
│   │   ├── AISpeechService.swift       # On-device AVSpeechSynthesizer TTS for AI Chat replies
│   │   ├── MCPClient.swift             # MCPClient JSON-RPC methods & MCPManager lifecycle/idle shutdown
│   │   ├── MCPModels.swift             # MCP server config, JSONValue, tool naming, Keychain secrets & truncation
│   │   └── MCPTransport.swift          # Local stdio Process & remote Streamable HTTP MCP transports
│   ├── Apps.swift                  # Application discovery (configurable paths), icon cache, launch
│   ├── Calculator.swift            # Pure-Swift recursive-descent math expression evaluator
│   ├── Calendar.swift              # EventKit calendar events, meeting links & in-panel event creation
│   ├── Clipboard.swift             # SQLite store + NSPasteboard monitor + Cmd+V auto-paste
│   ├── Contacts.swift              # Contacts framework search, formatting, URL builders & CNContactStoreDidChange sync
│   ├── Converter/
│   │   ├── CurrencyConverter.swift     # Frankfurter ECB currency converter & lazy disk-cached CurrencyRateStore
│   │   ├── DateDurationConverter.swift # Offline `time/days/weeks/hours until & since <date>` duration converter
│   │   ├── EpochConverter.swift        # Offline Unix timestamp ↔ ISO datetime converter
│   │   ├── TimeZoneConverter.swift     # Offline world clock (`time in <place>`) & 24h timezone conversion
│   │   └── UnitConverter.swift         # Inline physical/digital unit converter & unified converter orchestration
│   ├── DeveloperTools/
│   │   ├── CaseConverter.swift     # Multi-format case converter (camel, Pascal, snake, kebab, Train, Title, etc.)
│   │   ├── ColorConverter.swift    # HEX/RGB/HSL/HSB/OKLCH/CMYK/SwiftUI converter, WCAG contrast & NSColorSampler
│   │   ├── CronParser.swift        # 5-field POSIX/Vixie cron + @macro parser, description & next-run calculator
│   │   ├── Generator.swift         # Secure Generator & GeneratorSubcommand (String, PIN, UUID, Hex, Lorem Ipsum)
│   │   ├── HashGenerator.swift     # Unified CryptoKit MD5/SHA-1/256/384/512, HMAC, checksum compare & file hashing
│   │   ├── QRCodeGenerator.swift   # CoreImage CIQRCodeGenerator with L/M/Q/H levels, PNG save & clipboard copy
│   │   ├── RegexTester.swift       # Rubular-style NSRegularExpression tester, flags & capture group inspector
│   │   ├── StringInspector.swift   # Dual-pane character/word/line/byte/line-ending & Shannon entropy inspector
│   │   ├── TimestampConverter.swift # Multi-format Unix/ISO 8601/RFC 2822 timestamp converter
│   │   └── Transform.swift         # Dual-pane Base64/HTML/URL encode & decode and JWT decoder
│   ├── Dictation.swift             # SpeechAnalyzer/SpeechTranscriber on-device dictation & AVCaptureSession capture
│   ├── Emoji.swift                 # Bundled Unicode emoji catalog, skin-tone rendering & search
│   ├── Files.swift                 # mmap-backed UTF-8 file/folder index (files.index), exclusions & open/reveal
│   ├── Mail.swift                  # Read-only Envelope Index SQLite search, .emlx parser, message:// open & AppleScript triage/drafts
│   ├── Maps.swift                  # MapKit place search, directions/ETA, autocomplete & optional CoreLocation provider
│   ├── MenuBar.swift               # AXUIElement menu bar indexing, shortcut decoding & item triggering
│   ├── Music.swift                 # iTunesLibrary browser (Playlists/Songs/Albums/Artists) & Music.app AppleScript playback
│   ├── Notes.swift                 # Read-only NoteStore.sqlite search, applenotes:// open & AppleScript creation
│   ├── Podcasts.swift              # Read-only MTLibrary.sqlite show/episode browser & podcasts:// deep links
│   ├── Quicklinks.swift            # Parameterized URL/deep-link/folder shortcuts, alias triggers & fallbacks
│   ├── Reminders.swift             # EventKit reminders list, toggle/delete, and in-panel reminder creation
│   ├── Safari.swift                # AppleScript Safari tab listing/focus, Bookmarks.plist parser & History.db SQLite search
│   ├── Scripts.swift               # Custom script discovery, shell env resolver, JSON runner & actions
│   ├── Stocks.swift                # Watchlist quotes, chart ranges & live ticker search
│   ├── SystemCommands.swift        # Native macOS system actions, NSAlert confirmations & CoreAudio switchers
│   ├── Timer.swift                 # Countdown TimerManager, duration parser, notifications & sound
│   ├── Translator.swift            # Apple Translation on-device translator, language packs & AXSelectedText
│   ├── Weather.swift               # Open-Meteo forecast & geocoding client, WMO mapping, units & disk cache
│   └── Windows.swift               # AXUIElement layouts, geometry helpers, open window search
└── UI/
    ├── AISettingsView.swift        # Settings → AI pane (connections, MCP servers, quick actions, history)
    ├── ContactsLauncherViews.swift # Contact avatar & split-pane contact card preview
    ├── FloatingPanel.swift         # Borderless non-activating NSPanel over full-screen spaces
    ├── HotkeyRecorderView.swift    # Required & optional shortcut recorders for Settings
    ├── LauncherView.swift          # Spotlight-style SwiftUI search panel with breadcrumb & empty states
    ├── LauncherViewModel.swift     # Root/sub-view navigation, search ranking, and command execution
    ├── MapsLauncherViews.swift     # Inline MapKit Places split preview & Directions launcher UI
    ├── MenuBarItems.swift          # Dedicated Timer, Keep Awake, Calendar, Mail, Reminders, Weather & Script NSStatusItem controllers
    ├── SettingsView.swift          # macOS System Settings-style NavigationSplitView Settings UI
    └── WeatherDetailView.swift     # Weather forecast detail view (current, 24h hourly, 7-day, metrics grid)
CmdBarTests/
└── CmdBarTests.swift               # Swift Testing unit tests
```

## Build & Test Commands

Build the app:

```bash
xcodebuild -project CmdBar.xcodeproj -scheme CmdBar -destination 'platform=macOS' build
```

Run unit tests (`CmdBarTests`, uses Swift Testing):

```bash
xcodebuild -project CmdBar.xcodeproj -scheme CmdBar -destination 'platform=macOS' -only-testing:CmdBarTests test
```

Format Markdown documentation (`AGENTS.md`, `README.md`, `docs/`):

```bash
prettier --write AGENTS.md README.md "docs/**/*.md"
```

## Xcode Project & Compiler Settings

- **Folder-synchronized project**: `CmdBar.xcodeproj/project.xcproj` uses folder
  references for `CmdBar`, `CmdBarTests`, and `CmdBarUITests`. Adding or
  removing `.swift` files under those directories automatically updates target
  membership—no manual project file edits are needed for source files.
- **Non-sandboxed with Hardened Runtime**: `ENABLE_APP_SANDBOX = NO` and
  `ENABLE_HARDENED_RUNTIME = YES`. `CmdBar/CmdBar.entitlements` grants
  `com.apple.security.automation.apple-events` (required under Hardened Runtime
  for AppleScript/Safari Automation), and
  `INFOPLIST_KEY_NSAppleEventsUsageDescription` provides the macOS Automation
  prompt text. Do not re-enable App Sandbox.
- **Menu-bar accessory app**: `INFOPLIST_KEY_LSUIElement = YES` hides the Dock
  icon.
- **Swift concurrency & imports**:
  - `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` and
    `SWIFT_APPROACHABLE_CONCURRENCY = YES` are enabled. Mark pure data/utility
    types `nonisolated` when accessed from nonisolated contexts.
  - `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY = YES` is enabled.
    Explicitly import every framework used in a file (`AppKit`,
    `ApplicationServices`, `Carbon.HIToolbox`, `Foundation`, `Observation`,
    `Security`, `SQLite3`, `SwiftUI`).

## Conventions & Implementation Gotchas

- **Zero third-party dependencies**: Prefer Apple system frameworks (`AppKit`,
  `SwiftUI`, `Carbon.HIToolbox`, `ApplicationServices`, `Security`, `SQLite3`).
  Ask before adding external packages.
- **Previous app tracking & auto-paste**: Always capture
  `NSWorkspace.shared.frontmostApplication` _before_ activating CmdBar and
  showing `FloatingPanel` (`LauncherViewModel.prepareForShow`), preserving
  `previousApp` when switching scopes while CmdBar is already frontmost.
  **Auto-paste on Enter** lives in **Settings → General**, defaults to `true`,
  and applies uniformly to Clipboard, Developer Tools, Emoji, and Calculator
  (`⌘↩` always copies only). `pasteIntoPreviousApp` always re-activates
  `previousApp` even on copy-only so the user can immediately press `⌘V`.
- **Coordinate systems**: `NSScreen.visibleFrame` uses Cocoa bottom-left
  coordinates, whereas `AXUIElement` uses Quartz top-left coordinates relative
  to the primary screen height. Convert via
  `Windows.cocoaToQuartzRect(_:primaryScreenHeight:)`.
- **Clipboard privacy & testing**:
  - `ClipboardMonitor` must continue skipping concealed/transient pasteboard
    types (`org.nspasteboard.ConcealedType`, `org.nspasteboard.TransientType`,
    `org.nspasteboard.AutoGeneratedType`, `com.agilebits.onepassword`) and
    suppressing its own pasteboard writes.
  - Always pass a temporary or `:memory:` database path to
    `ClipboardStore(databasePath:)` in unit tests—never touch the user's real
    SQLite database.
- **macOS Permissions**:
  - **Accessibility**: Required for window positioning/sizing, full AX window
    search, and synthetic `Cmd+V` auto-paste.
  - **Automation (Safari)**: Required for listing/focusing Safari tabs; needs
    `com.apple.security.automation.apple-events` under Hardened Runtime.
  - **Full Disk Access**: Required for reading
    `~/Library/Safari/Bookmarks.plist`.
  - **Microphone & Speech Recognition**: Required for on-device Dictation; needs
    `com.apple.security.device.audio-input` under Hardened Runtime.
- **Keyboard navigation**: Panel key handling (`↑`/`↓`/`←`/`→`, `⌃N`/`⌃P`,
  `⌃H`/`⌃J`/`⌃K`/`⌃L`, `↩`, `⌘↩`, `⌘⌫`, `⌘R`, `⌘,`, `⎋`) is handled via
  `NSEvent.addLocalMonitorForEvents` in `CmdBarApp.swift` while the panel is key
  so the search field stays focused without system beeps. Only `⎋` navigates
  back; plain `⌫` only deletes text.
- **UI & Settings conventions**:
  - **Launcher**: Keep result rows clean without inline action buttons or inline
    shortcut hints in subtitles; surface available actions exclusively in the
    context-aware footer bar (never include `⌘, Settings` in the footer). Prefer
    outlined SF Symbols across commands and Settings sidebar items
    (`.inset.filled` for window layouts), and keep search placeholders unified
    (`"Search…"` for root, `"Search <scope>…"` for sub-views). Style inline
    search-bar `Menu` pickers (model, calendar range, dictation language, etc.)
    uniformly with a plain `Text` label
    (`.font(.system(size: 12, weight: .medium))`, `.foregroundStyle(.primary)`),
    `.menuStyle(.borderlessButton)`, and outer
    `.padding(.horizontal, 8).padding(.vertical, 4).background(Color.primary.opacity(0.08), in: Capsule()).fixedSize()`
    so macOS's native dropdown chevron renders inside the capsule. When a
    sub-view disables the search `TextField` (e.g. UUID), restore
    `isSearchFocused = true` on re-enable via
    `.onChange(of: viewModel.isSearchInputDisabled)`.
  - **Search ranking & keywords**: In root search, specific subcommands (`+480`)
    intentionally rank above parent root commands (`+420`) on keyword matches
    (e.g. `"uuid"` → **Generate UUID**, `"tabs"` → **Safari: Tabs**), while
    exact root titles still rank root commands first. Avoid overly generic
    keywords (like `"open"`) that cause false matches.
  - **Settings**: Use `NavigationSplitView` (with mutable `columnVisibility` so
    the sidebar toggle works and keeps unified toolbar proportions) with
    monochrome sidebar icons (`Label` with `.foregroundStyle(.primary)` on the
    icon), single-line form rows (no caption subtitles), a headerless top
    `Section` per pane (headers only on distinct sub-sections),
    `"Enable <Feature>"` as the first toggle in each feature pane (persisted via
    `SettingsStore.disabledRootCommands` and included in `SettingsSnapshot`),
    `"Toggle <Feature>"` labels for global shortcut rows, and all macOS
    permissions grouped under **General → Permissions**. When adding a new
    `RootCommand`, gate its root overview/search results in `LauncherViewModel`,
    its hotkeys in `CmdBarApp.registerHotkeys()`, any background/menu-bar side
    effects, and add an `"Enable <Feature>"` toggle in `SettingsView`.
  - **Controls**: Keep Settings buttons at standard `.regular` control size
    (`.small` on steppers only), place `Clear` / `Reset` to the left of shortcut
    recorder buttons so buttons align flush-right, and use a `ZStack` with a
    `.hidden()` `"Record Shortcut"` placeholder so recorded and unrecorded
    shortcut buttons share identical width.
  - **User-facing strings**: Use **Title Case** for window/sheet/alert/section
    headers, commands, subcommands, buttons, menu items, footer actions, and
    short form row labels, and **Sentence case** for toggles, tooltips
    (`.help`), placeholders, subtitles, status toasts, empty states, and error
    messages. Standardize Settings reset buttons to `"Reset"` and row clear
    buttons to `"Clear"` (keeping specific destructive labels like
    `"Clear History"` in confirmation dialogs). Use
    `"<Permission> is required to <action>."` for permission empty states and
    `"Open <X> Settings"` for settings action buttons (`"Open Settings"` inside
    Settings panes). Omit trailing periods on short single-line empty states,
    use `…` only on sheet-opening buttons and search prompts (not menus or
    subcommands), and pluralize all Settings counts (`1 item` / `2 items`).
- **Documentation**: When adding or changing user-facing features, shortcuts,
  settings, permissions, script headers, or source files, update the relevant
  `docs/` pages (`docs/commands/<feature>.md`, `docs/permissions.md`,
  `docs/keyboard-shortcuts.md`, `docs/README.md`), `README.md`, and `AGENTS.md`
  in the same change, then run
  `prettier --write AGENTS.md README.md "docs/**/*.md"`.
