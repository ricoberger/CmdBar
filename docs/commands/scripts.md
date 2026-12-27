# Custom Scripts

CmdBar automatically discovers any executable file (`chmod +x`) in your scripts
folder (default `~/.config/cmdbar/scripts/`, configurable under **Settings →
Scripts**). Discovered scripts appear under **Scripts**, are directly searchable
from root search, and can each be assigned an optional global shortcut.

## Header Metadata

Add optional `@cmdbar.*` comments near the top of a script (`#` or `//` comments
within the first 40 lines):

```bash
#!/usr/bin/env bash
# @cmdbar.title Pull Requests
# @cmdbar.subtitle Open GitHub pull requests
# @cmdbar.icon arrow.triangle.pull
# @cmdbar.keywords prs, github, reviews
```

| Header             | Default     | Description                                                                                                                     |
| ------------------ | ----------- | ------------------------------------------------------------------------------------------------------------------------------- |
| `@cmdbar.title`    | File name   | Display name in CmdBar and Settings                                                                                             |
| `@cmdbar.subtitle` | Script path | Subtitle shown under **Scripts** and in root search                                                                             |
| `@cmdbar.icon`     | `terminal`  | SF Symbol name                                                                                                                  |
| `@cmdbar.keywords` | _(none)_    | Comma-separated hidden search terms matched in root search                                                                      |
| `@cmdbar.menubar`  | `false`     | Set to `true` to show the script's icon in the menu bar (runs on click with dropdown items and `⌘`-alternate secondary actions) |
| `@cmdbar.ai`       | _(none)_    | Optional usage instructions for AI Chat built-in `Scripts` tools (repeat across multiple lines to add more context)             |

## JSON Output Format

When selected, CmdBar runs the script using your login + interactive shell
environment (so `PATH` and exported variables from your shell profile are
available) and expects a JSON object on `stdout`. Pressing `⌘R` re-runs the
script with `CMDBAR_REFRESH=1` set in the environment. When `filters` are
provided, CmdBar displays a filter dropdown in the search bar (`⇥` / `⇧⇥` cycles
options).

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
      "preview": "## #42 Add custom script support\n\nAdds executable script discovery and JSON rendering.",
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

### Top-Level Fields

| Field            | Required | Description                                                                                                         |
| ---------------- | -------- | ------------------------------------------------------------------------------------------------------------------- |
| `items`          | Yes      | Array of result items                                                                                               |
| `filters`        | No       | Optional array of `{ "id": "...", "title": "...", "all": false }` options shown as a search-bar dropdown (`⇥`/`⇧⇥`) |
| `filterMode`     | No       | `"client"` (default, filters `items` locally) or `"script"` (re-runs script with `CMDBAR_FILTER=<id>` on change)    |
| `selectedFilter` | No       | Initial filter `id` to select (defaults to the first entry in `filters`)                                            |
| `form`           | No       | Optional `⌘N` form definition (`{ "title", "submitLabel", "command": [...], "fields": [...] }`)                     |

### Item Fields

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
| `preview`         | No       | Optional Markdown string rendered in the `⌘Y` split-pane preview                |
| `action`          | No       | Primary action triggered on `↩`                                                 |
| `secondaryAction` | No       | Secondary action triggered on `⌘↩`                                              |

### Action Types

Each `action` / `secondaryAction` object has a `type`, an optional `label` shown
in the footer bar, and a type-specific payload:

- **`open`**: Opens a URL or local file path via macOS
  (`{ "type": "open", "target": "https://...", "label": "Open" }`)
- **`copy`**: Copies text to the clipboard (respects **Auto-paste on Enter**;
  `{ "type": "copy", "text": "...", "label": "Copy" }`)
- **`run`**: Runs an argv array asynchronously in the background
  (`{ "type": "run", "command": ["cmd", "arg1"], "label": "Run" }`)

## Forms (`⌘N`)

When a script includes a `form` object with a non-empty `command` and `fields`,
pressing `⌘N` opens an in-panel form (`⌘↩` submits, `⎋` cancels). CmdBar pipes a
JSON object `{ "<field.id>": <value>, ... }` to `form.command` on `stdin`; exit
`0` closes the form and reloads the script list, while a non-zero exit keeps the
form open and displays `stderr` inline.

### Form Definition

| Field         | Required | Description                                                         |
| ------------- | -------- | ------------------------------------------------------------------- |
| `command`     | Yes      | Argv array executed on `⌘↩` with the form values as JSON on `stdin` |
| `fields`      | Yes      | Non-empty array of form field objects                               |
| `title`       | No       | Breadcrumb and header title (defaults to `"New <Script Title>"`)    |
| `submitLabel` | No       | Footer label for `⌘↩` (defaults to `"Create"`)                      |

### Form Fields

| Field          | Required | Description                                                                                               |
| -------------- | -------- | --------------------------------------------------------------------------------------------------------- |
| `id`           | Yes      | Unique key used in the submitted JSON payload                                                             |
| `type`         | Yes      | Field control: `text`, `textarea`, `select`, `toggle`, or `datetime` (submitted as ISO 8601)              |
| `label`        | No       | Row label shown to the left of the control (defaults to `id`)                                             |
| `placeholder`  | No       | Placeholder text for `text` / `textarea`, or checkbox label for `toggle`                                  |
| `defaultValue` | No       | Initial value (`boolean` for `toggle`, `string` for `text` / `textarea` / `select` / ISO 8601 `datetime`) |
| `options`      | No       | Array of `{ "id": "...", "title": "..." }` choices for `select` fields                                    |

## Shortcuts

| Shortcut   | Action                                                                         |
| ---------- | ------------------------------------------------------------------------------ |
| `↩`        | Open script or run item's primary `action`                                     |
| `⌘↩`       | Run item's `secondaryAction` (or copy only for `copy` actions), or submit form |
| `⇥` / `⇧⇥` | Cycle `filters` dropdown (when defined)                                        |
| `⌘R`       | Refresh script (`CMDBAR_REFRESH=1`)                                            |
| `⌘N`       | Open script `form` (when defined)                                              |
| `⌘Y`       | Toggle split-pane preview (when item defines `preview`)                        |

## Settings (`Settings → Scripts`)

- Optional global shortcut (**Toggle Scripts**)
- Configurable **Scripts Folder** (default `~/.config/cmdbar/scripts/`)
- **Refresh Scripts** button and per-script global shortcuts
