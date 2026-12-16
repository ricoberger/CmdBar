# Quicklinks

Create unlimited static and parameterized shortcuts for websites, app deep links
(`obsidian://`, `slack://`, `vscode://`), and local files or folders
(`~/Projects`).

## Features

- **Parameterized Placeholders**: Use a single named `{name}` placeholder in any
  target URL or path (e.g. `https://github.com/search?q={query}` or
  `https://jira.example.com/browse/{ticket}`), with position-aware
  percent-encoding.
- **Inline Alias Triggers**: Type `<alias> <argument>` directly in root search
  (e.g. `gh swift`, `g macos`) to open a parameterized quicklink immediately.
- **Root Search Fallbacks**: Mark quicklinks as fallbacks (`Use as Fallback`,
  defaulting to **Google** and **GitHub**) so unmatched root search queries can
  be sent straight to your preferred search engines.
- **Per-Quicklink Hotkeys**: Assign a dedicated global shortcut to any
  quicklink.
- **Built-in Presets**: Quickly add common search engines and developer links
  from **Settings → Quicklinks**.

## Shortcuts

| Shortcut | Action                                    |
| -------- | ----------------------------------------- |
| `↩`      | Open URL, deep link, or local file/folder |
| `⌘↩`     | Copy URL or reveal local path in Finder   |

## Settings (`Settings → Quicklinks`)

- Optional global shortcut (**Toggle Quicklinks**)
- Add, edit, reorder, or remove quicklinks (title, alias, target, fallback
  toggle, and per-quicklink shortcut)
- Presets and Reset option
