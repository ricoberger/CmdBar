# Podcasts

Browse your followed Apple Podcasts shows and episodes and jump straight to them
in Apple Podcasts.

## Features

- **Fast Read-Only Search**: Queries Apple Podcasts' local `MTLibrary.sqlite`
  database in read-only mode without launching Podcasts.app.
- **Inline View Dropdown**: Switch between **Shows** and **Episodes** (all
  episodes across followed shows, newest first) using the search-bar dropdown
  (`⇥` / `⇧⇥`).
- **Show Drill-Down**: Press `⌘↩` on a show to browse and search its episodes
  (`⎋` returns to the shows list), or press `↩` to open the show directly in
  Apple Podcasts.
- **Direct Episode Links**: Press `↩` on any episode to open it directly in
  Apple Podcasts (`podcasts://…`).

## Shortcuts

| Shortcut   | Action                                             |
| ---------- | -------------------------------------------------- |
| `↩`        | Open selected show or episode in Apple Podcasts    |
| `⌘↩`       | Browse selected show's episodes                    |
| `⇥` / `⇧⇥` | Cycle views (**Shows**, **Episodes**)              |
| `⌘R`       | Refresh shows or episodes                          |
| `⎋`        | Step back from a show's episodes to the shows list |

## Permissions & Settings

- **Permissions**: May require **Full Disk Access** on macOS versions that
  restrict reading
  `~/Library/Group Containers/243LU875E5.groups.com.apple.podcasts/Documents/MTLibrary.sqlite`.
- **Settings (`Settings → Podcasts`)**: Enable/disable Podcasts, optional global
  shortcut (**Toggle Podcasts**), and **Default View**.
