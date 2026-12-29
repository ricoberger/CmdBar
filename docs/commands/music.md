# Music

Browse your Apple Music library and playlists and start playback directly from
CmdBar without leaving your current app.

## Features

- **Fast Library Browsing**: Reads your Apple Music library and playlists via
  Apple's `iTunesLibrary` framework without launching Music.app.
- **Inline View Dropdown**: Switch between **Playlists**, **Songs**, **Albums**,
  and **Artists** using the search-bar dropdown (`⇥` / `⇧⇥`). Internal system
  master playlists (such as _Library_ or _Downloaded_) are hidden automatically.
- **Drill-Down Navigation**: Press `⌘↩` on a playlist, album, or artist to
  browse and fuzzy-search its tracks (`⎋` returns to the previous list).
- **Background Playback**: Press `↩` on any song, playlist, album, or artist to
  start playback in Apple Music without bringing Music.app to the foreground.

## Shortcuts

| Shortcut   | Action                                                          |
| ---------- | --------------------------------------------------------------- |
| `↩`        | Play selected song, playlist, album, or artist in background    |
| `⌘↩`       | Open playlist, album, or artist tracks                          |
| `⇥` / `⇧⇥` | Cycle views (**Playlists**, **Songs**, **Albums**, **Artists**) |
| `⌘R`       | Refresh library                                                 |
| `⎋`        | Step back from a playlist/album/artist to the list              |

## Permissions & Settings

- **Permissions**: Requires **Media & Apple Music** access to read your library
  and playlists, and **Automation (Music)** when starting playback via
  AppleScript (both prompted automatically by macOS on first use).
- **Settings (`Settings → Music`)**: Enable/disable Music, optional global
  shortcut (**Toggle Music**), and **Default View**.
