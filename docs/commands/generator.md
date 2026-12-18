# Generator

Cryptographically secure random value generator powered by `SecRandomCopyBytes`
with rejection sampling.

## Subcommands

All subcommands are searchable directly from root search or under **Generator**:

- **Generator: String** — Random string (default `32` characters; configurable
  lowercase, uppercase, digits, symbols, and exclude-ambiguous option).
- **Generator: PIN** — Random numeric PIN (default `6` digits).
- **Generator: UUID** — UUID v4 (random) or RFC 9562 UUID v7 (time-sortable);
  press `⇥` / `⇧⇥` or use the search-bar menu to switch versions.
- **Generator: Hex** — Random hexadecimal string (default `32` characters).
- **Generator: Lorem Ipsum** — Placeholder text by word count (default `50`
  words).

## Inline Length Override

Inside **String**, **PIN**, **Hex** (`1–256`), and **Lorem Ipsum** (`1–650`),
type a number in the search field to adjust the generated length or word count
live.

## Shortcuts

| Shortcut   | Action                                                        |
| ---------- | ------------------------------------------------------------- |
| `↩`        | Copy and auto-paste generated value                           |
| `⌘↩`       | Copy value only                                               |
| `⇥` / `⇧⇥` | Switch UUID version (`v4` / `v7`, inside **Generator: UUID**) |
| `⌘R`       | Regenerate a new value                                        |

## Settings (`Settings → Generator`)

- Default lengths for String, PIN, Hex, and Lorem Ipsum word count
- Character set toggles for String (lowercase, uppercase, digits, symbols,
  exclude ambiguous characters)
