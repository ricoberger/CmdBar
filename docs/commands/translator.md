# Translator

On-device dual-pane translator powered by Apple's `Translation` and
`NaturalLanguage` frameworks.

## Features

- **100% On-Device**: Uses locally installed Apple Translation language packs —
  no external API keys or network requests required once packs are downloaded.
- **Smart Auto-Detection & Bilingual Flipping**: Automatically detects the
  source language and flips between your configured **Default Target Language**
  and **Fallback Target Language** (for example, English ↔ German).
- **Selected-Text Pre-fill**: Optionally reads selected text from the frontmost
  app via Accessibility (`AXSelectedText`) when opened.
- **Quick Switch Languages**: Cycle through your configured target languages
  with `⇥` / `⇧⇥` or swap source and target languages with `⌘S`.

## Shortcuts

| Shortcut   | Action                              |
| ---------- | ----------------------------------- |
| `↩`        | Copy and auto-paste translation     |
| `⌘↩`       | Copy translation only               |
| `⇧↩`       | Insert newline in input text        |
| `⇥` / `⇧⇥` | Cycle Quick Switch target languages |
| `⌘S`       | Swap source and target languages    |

## Permissions & Settings

- **Permission**: Optional **Accessibility** permission if **Auto-fill selected
  text** is enabled.
- **Settings (`Settings → Translator`)**: Optional global shortcut (**Toggle
  Translator**), **Default Target Language**, **Fallback Target Language**,
  **Auto-fill selected text**, **Quick Switch Languages**, and on-demand
  **Language Packs** downloads.
