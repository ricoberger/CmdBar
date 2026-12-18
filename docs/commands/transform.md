# Transform

Dual-pane text encoder, decoder, hasher, and JWT inspector powered by
`Foundation` and `CryptoKit`.

## Subcommands

All subcommands are searchable directly from root search or under **Transform**:

- **Transform: Base64** — Encode UTF-8 text to standard Base64 or decode
  standard and URL-safe (`-`/`_`, unpadded) Base64 strings. Press `⇥` / `⇧⇥` or
  use the search-bar menu to switch between **Encode** and **Decode**.
- **Transform: URL** — Percent-encode URL components (RFC 3986 unreserved
  characters) or decode percent-encoded strings. Press `⇥` / `⇧⇥` or use the
  search-bar menu to switch between **Encode** and **Decode**.
- **Transform: MD5** — Compute the lowercase hexadecimal MD5 digest of the input
  text.
- **Transform: SHA-256** — Compute the lowercase hexadecimal SHA-256 digest of
  the input text.
- **Transform: JWT Decode** — Decode a JWT (with optional leading `Bearer `
  prefix) into pretty-printed JSON (`{ "header": ..., "payload": ... }`) and
  show human-readable `exp` status when present.

## Shortcuts

| Shortcut   | Action                                                       |
| ---------- | ------------------------------------------------------------ |
| `↩`        | Copy and auto-paste transformed output                       |
| `⌘↩`       | Copy transformed output only                                 |
| `⇧↩`       | Insert newline in the input pane                             |
| `⇥` / `⇧⇥` | Switch **Encode** / **Decode** (inside **Base64** & **URL**) |
| `⎋`        | Navigate back                                                |

## Settings (`Settings → Transform`)

- **Enable Transform** — Show or hide Transform in root overview and search
- **Auto-fill selected text** — Pre-fill the input pane with selected text from
  the frontmost app via Accessibility (`AXSelectedText`)
