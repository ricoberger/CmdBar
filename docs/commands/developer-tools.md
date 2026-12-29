# Developer Tools

Built-in developer utilities for generating secure random values and encoding,
decoding, hashing, and inspecting text.

## Subcommands

All subcommands are searchable directly from root search or under **Developer
Tools** (keywords: `dev`, `dev tools`, `developer`, `generator`, `transform`):

### Generators

Powered by `SecRandomCopyBytes` with rejection sampling:

- **Generate String** — Random string (default `32` characters; configured in
  **Settings → Developer Tools → Generate String**). Click the inline
  **Options** popover in the search bar to temporarily toggle lowercase,
  uppercase, digits, symbols, **Exclude ambiguous characters** (`0`, `O`, `o`,
  `1`, `l`, `I`, `|`), or **Exclude shell-unsafe symbols** (restricting symbols
  to `@-_=+:,.`) for the current session without changing your defaults.
- **Generate PIN** — Random numeric PIN (default `6` digits).
- **Generate UUID** — UUID v4 (random) or RFC 9562 UUID v7 (time-sortable);
  press `⇥` / `⇧⇥` or use the search-bar menu to switch versions.
- **Generate Hex** — Random hexadecimal string (default `32` characters).
- **Lorem Ipsum** — Placeholder text by word count (default `50` words).

Inside **Generate String**, **Generate PIN**, **Generate Hex** (`1–256`), and
**Lorem Ipsum** (`1–650`), type a number in the search field to adjust the
generated length or word count live.

### Case Converter

- **Case Converter** — Convert text into 13 common identifier and prose cases at
  once: **camelCase**, **PascalCase**, **snake_case**, **SCREAMING_SNAKE_CASE**,
  **kebab-case**, **Train-Case**, **dot.case**, **path/case**, **Title Case**,
  **Title Case (APA)** (lowercases minor articles, short conjunctions, and short
  prepositions except the first and last word, e.g. `this is a test` →
  `This Is a Test`), **Sentence case**, **UPPERCASE**, and **lowercase**. Splits
  words across separators, camelCase/PascalCase boundaries, acronyms
  (`HTTPServer` → `http_server`), and `digit → Uppercase` transitions
  (`base64Encode` → `base64_encode`), while **UPPERCASE** and **lowercase**
  transform the raw trimmed input directly. When **Auto-fill selected text** is
  enabled, selected text from the frontmost app (up to 500 characters, with
  newlines collapsed to spaces) is pre-filled automatically.

### Color Converter

- **Color Converter** — Convert colors between **HEX** (`#RGB`, `#RGBA`,
  `#RRGGBB`, `#RRGGBBAA`), **RGB / RGBA**, **HSL / HSLA**, **HSB / HSV**,
  **OKLCH**, **CMYK**, **SwiftUI** (`Color(red:green:blue:)`), **Flutter**
  (`Color(0xAARRGGBB)`), and 148 CSS named colors (`rebeccapurple`, `coral`,
  `cornflowerblue`, etc.). Displays a live color swatch banner with exact CSS
  name (when matched) and WCAG 2.1 contrast ratios against White and Black
  (`AAA`, `AA`, `AA Large`, `Fail`). Press `⌘P` to sample any pixel on screen
  via macOS's native `NSColorSampler` eyedropper. When **Auto-fill selected
  text** is enabled, valid color strings selected in the frontmost app are
  pre-filled automatically.

### Cron Parser

- **Cron Parser** — Explain standard 5-field Vixie/POSIX cron expressions
  (`minute hour day-of-month month day-of-week`, supporting `*`, `,`, `-`, `/`,
  `JAN–DEC`, `SUN–SAT`, and `0`/`7` for Sunday) and `@` macros (`@hourly`,
  `@daily`, `@midnight`, `@weekly`, `@monthly`, `@yearly`, `@annually`). Shows a
  human-readable schedule summary, a 5-field breakdown strip highlighting any
  syntax error per field, and the next 5 scheduled run times in **Local** or
  **UTC** (`⇥` / `⇧⇥` or search-bar menu). Opening with an empty query shows
  clickable common schedules and a field/operator reference; pressing `↩` / `⌘↩`
  pastes/copies the cron expression, and `⌘R` refreshes upcoming run times. When
  **Auto-fill selected text** is enabled, valid cron expressions selected in the
  frontmost app are pre-filled automatically.

### Regex Tester

- **Regex Tester** — Test ICU / PCRE-style regular expressions
  (`NSRegularExpression`) against a multi-line **Test String** with live match
  highlighting, match counts, numbered & named (`(?<name>…)`) capture group
  breakdowns, and inline syntax errors. Click the search-bar **Flags** popover
  to toggle `i` (case insensitive), `m` (multiline `^`/`$`, enabled by default),
  `s` (dot matches newline), and `x` (ignore whitespace & comments). Opening
  with an empty pattern displays a Rubular-style quick reference; press `⇥` /
  `⇧⇥` to switch focus between Pattern and Test String, `⇧↩` for newlines in
  Test String, and `↩` / `⌘↩` to paste/copy the regex pattern. When **Auto-fill
  selected text** is enabled, the frontmost app's selection pre-fills **Test
  String**.

### Timestamp Converter

- **Timestamp Converter** — Convert Unix timestamps (`s`, `ms`, `µs`, `ns`,
  signed integers/decimals, or explicit unit suffixes), ISO 8601 dates, and RFC
  2822 / HTTP dates into all common formats at once: **Local**, **ISO 8601
  (UTC)**, **ISO 8601 (Local)**, **Unix Seconds**, **Unix Milliseconds**, **Unix
  Microseconds**, **Unix Nanoseconds**, **RFC 2822**, and **Relative**. Opening
  with an empty query (or `now`) shows the current time; press `⌘R` to refresh,
  or `↩` / `⌘↩` to paste/copy any row. When **Auto-fill selected text** is
  enabled, valid timestamps or dates selected in the frontmost app are
  pre-filled automatically.

### Hash

- **Hash** — Unified `CryptoKit` hash calculator that computes **MD5**,
  **SHA-1**, **SHA-256**, **SHA-384**, and **SHA-512** digests simultaneously
  from text or a file. Enter an optional **HMAC Key** to compute keyed HMAC
  digests across all five algorithms, or paste an expected digest into **Compare
  Hash** for live case-insensitive checksum verification. Press `⌘O` or drop a
  file onto the panel to stream-hash any local file in chunks (`⌘⌫` clears the
  selected file). When **Auto-fill selected text** is enabled, selected text
  from the frontmost app is pre-filled automatically.

### QR Code Generator

- **QR Code Generator** — Generate a crisp, scannable QR code
  (`CIQRCodeGenerator`) from any text or URL with live preview. Press `⇥` / `⇧⇥`
  (or use the search-bar menu) to switch error correction levels (**Low 7%**,
  **Medium 15%**, **Quartile 25%**, **High 30%**). Press `↩` to save the
  rendered PNG via **Save PNG…**, or `⌘↩` to copy the PNG image directly to the
  clipboard (no auto-paste). When **Auto-fill selected text** is enabled,
  selected text from the frontmost app is pre-filled automatically.

### String Inspector

- **String Inspector** — Dual-pane text analyzer that displays live
  **Characters** (and Unicode scalars when different), **Words**, **Lines** (and
  non-empty lines), **UTF-8 / UTF-16 Bytes**, **Line Endings** (`LF`, `CRLF`,
  `CR`, `Mixed`, or `None`), **Character Set** (`ASCII` / `Unicode` and unique
  character count), and **Shannon Entropy** (`bits/char` and total bits). Click
  any metric row to copy its value, or press `↩` / `⌘↩` to paste/copy the full
  summary. When **Auto-fill selected text** is enabled, selected text from the
  frontmost app pre-fills the input pane.

### Text Transforms

Dual-pane text encoder, decoder, and JWT inspector powered by `Foundation`:

- **Base64 Encode / Decode** — Encode UTF-8 text to standard Base64 or decode
  standard and URL-safe (`-`/`_`, unpadded) Base64 strings. Press `⇥` / `⇧⇥` or
  use the search-bar menu to switch between **Encode** and **Decode**.
- **HTML Encode / Decode** — Encode HTML special characters (`&`, `<`, `>`, `"`,
  `'`) into entities or single-pass decode named (`&amp;`, `&lt;`, `&copy;`,
  etc.) and numeric decimal/hex (`&#39;`, `&#x1F600;`) entities. Press `⇥` /
  `⇧⇥` or use the search-bar menu to switch between **Encode** and **Decode**.
- **URL Encode / Decode** — Percent-encode URL components (RFC 3986 unreserved
  characters) or decode percent-encoded strings. Press `⇥` / `⇧⇥` or use the
  search-bar menu to switch between **Encode** and **Decode**.
- **JWT Decode** — Decode a JWT (with optional leading `Bearer ` prefix) into
  pretty-printed JSON (`{ "header": ..., "payload": ... }`) and show
  human-readable `exp` status when present.

## Shortcuts

| Shortcut   | Action                                                                                                                            |
| ---------- | --------------------------------------------------------------------------------------------------------------------------------- |
| `↩`        | Copy and auto-paste generated or transformed output; in **QR Code Generator**, save PNG…                                          |
| `⌘↩`       | Copy output only (in **QR Code Generator**, copy PNG image to clipboard)                                                          |
| `⇧↩`       | Insert newline in the input pane (text transforms, **String Inspector**, and **Regex Tester**)                                    |
| `⇥` / `⇧⇥` | Switch UUID version (`v4` / `v7`), **Encode** / **Decode**, **Local** / **UTC**, **QR Code** error correction, or **Regex** field |
| `⌘O`       | Pick a file to hash (**Hash**)                                                                                                    |
| `⌘⌫`       | Clear the selected file (**Hash**)                                                                                                |
| `⌘R`       | Regenerate a new value (generators) or refresh `now` (**Timestamp Converter** / **Cron Parser**)                                  |
| `⌘P`       | Pick a color from the screen (**Color Converter**)                                                                                |
| `⎋`        | Navigate back                                                                                                                     |

## Settings (`Settings → Developer Tools`)

- **Enable Developer Tools** — Show or hide Developer Tools in root overview and
  search
- **Toggle Developer Tools** — Optional global shortcut to open Developer Tools
  directly
- **Auto-fill selected text** — Pre-fill text transform input panes with
  selected text from the frontmost app via Accessibility (`AXSelectedText`)
- **Generators** — Default lengths for PIN, Hex, and Lorem Ipsum word count
- **Generate String** — Default length, character set toggles (lowercase,
  uppercase, digits, symbols, exclude ambiguous characters, exclude shell-unsafe
  symbols), and live sample preview
