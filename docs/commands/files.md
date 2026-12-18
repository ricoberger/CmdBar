# Files

Fast fzf-style full-path fuzzy finder for files and folders (including hidden
files).

## Features

- **Full-Path Fuzzy Matching**: Matches across directory segments and file names
  simultaneously.
- **Stale-While-Revalidate Indexing**: Displays cached results immediately from
  an `mmap`-backed index while refreshing in the background.
- **Configurable Search Paths**: Defaults to `~/Documents`, `~/Downloads`,
  `~/Desktop`, and iCloud Drive.
- **Configurable Exclusions**: Defaults to common VCS, macOS, IDE, build, cache,
  and dependency patterns (`.git`, `.DS_Store`, `.idea`, `.vscode`,
  `node_modules`, `dist`, `build`, `bin`, `target`, `.build`, `.dart_tool`,
  `.venv`, `vendor`, `.terraform`, `*.log`, etc.).

## Shortcuts

| Shortcut | Action                    |
| -------- | ------------------------- |
| `↩`      | Open file or folder       |
| `⌘↩`     | Reveal in Finder          |
| `⌘Y`     | Toggle split-pane preview |

## Settings (`Settings → Files`)

- Optional global shortcut (**Toggle Files**)
- Manual **Refresh Index** button
- Add, remove, or reset **Search Paths** and **Exclusions**
