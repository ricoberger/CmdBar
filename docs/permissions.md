# Permissions

CmdBar is a non-sandboxed menu-bar app with Hardened Runtime enabled.
Permissions are optional — you only need to grant the ones used by the features
you enable.

All permissions can be checked and managed under **Settings → General →
Permissions**.

| Permission              | Used By                                                                                    | Notes                                                                                                                                                                                                                                                    |
| ----------------------- | ------------------------------------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Accessibility**       | Windows, Menu Bar, Auto-paste (`⌘V`), Translator & AI Quick Actions selected-text pre-fill | Required for moving/resizing windows, listing open windows, reading app menu bars, synthetic paste, and reading `AXSelectedText`.                                                                                                                        |
| **Full Disk Access**    | Safari (Bookmarks, Reading List & History), Notes, Mail, Podcasts                          | Required to read `~/Library/Safari/Bookmarks.plist`, `~/Library/Safari/History.db` (and Safari Profile history DBs), Apple Notes' `NoteStore.sqlite`, Apple Mail's `Envelope Index` / `.emlx` files, and Apple Podcasts' `MTLibrary.sqlite` (read-only). |
| **Automation**          | Safari (Tabs), Notes (Create Note), Mail (Read/Unread, Trash, Compose Draft), Music (Play) | Prompted automatically by macOS when interacting with Safari, Notes, Mail, or Music via AppleScript.                                                                                                                                                     |
| **Media & Apple Music** | Music                                                                                      | Required by `iTunesLibrary` to read your Apple Music library and playlists (prompted automatically by macOS on first use).                                                                                                                               |
| **Calendar**            | Calendar                                                                                   | EventKit access to read upcoming events and create new events.                                                                                                                                                                                           |
| **Contacts**            | Contacts                                                                                   | Contacts framework access to search contacts, preview details, and power opt-in AI Built-in Tools.                                                                                                                                                       |
| **Reminders**           | Reminders                                                                                  | EventKit access to read, complete, delete, and create reminders.                                                                                                                                                                                         |
| **Microphone**          | Dictation                                                                                  | Audio input capture for on-device speech-to-text.                                                                                                                                                                                                        |
| **Speech Recognition**  | Dictation                                                                                  | Apple `SpeechAnalyzer` / `SpeechTranscriber` on-device transcription.                                                                                                                                                                                    |
| **Location**            | Maps, Weather (optional)                                                                   | Optional CoreLocation access for nearby place biasing, distances, **Current Location** directions/weather, and AI `get_current_location` / `get_weather`. Explicit queries work without permission.                                                      |
| **Bluetooth**           | System (Bluetooth Devices)                                                                 | Required by `IOBluetooth` to list paired Bluetooth devices and toggle connections.                                                                                                                                                                       |

## Troubleshooting: Permissions Not Recognized After Switching Builds

Xcode debug builds (`Apple Development`) and release builds
(`Developer ID Application`) share the same bundle identifier
(`de.ricoberger.CmdBar`) but use different signing identities. macOS binds
Accessibility, Full Disk Access, and Automation grants to the app's code
signature, so System Settings may show **CmdBar** enabled while the newly
installed build is still denied access.

Toggling the switches off and on is not enough:

1. Remove **CmdBar** with the `−` button in **System Settings → Privacy &
   Security** and re-add `/Applications/CmdBar.app`, **or**
2. Reset all TCC entries and relaunch CmdBar:

```bash
tccutil reset All de.ricoberger.CmdBar
```

> **Tip:** macOS never prompts or auto-adds apps for **Full Disk Access**. After
> resetting, drag the CmdBar app icon shown next to **Full Disk Access** in
> **Settings → General → Permissions** directly into **System Settings → Privacy
> & Security → Full Disk Access** (or click `+` and select the running
> `CmdBar.app` bundle).
