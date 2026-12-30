# System

Native macOS system actions and `CoreAudio`-backed audio device switchers — all
searchable directly from root search and individually assignable to global
shortcuts.

## Available Commands

### Audio & Media

- **Audio Output** — Interactive default audio output device switcher
- **Audio Input** — Interactive default audio input device switcher
- **Set Volume** — Set output volume to a custom percentage
- **Turn Volume Up** / **Turn Volume Down** — Adjust output volume by 5%
- **Toggle Mute** — Mute or unmute default audio output
- **Toggle Microphone Mute** — Mute or unmute default audio input
- **Play / Pause**, **Next Track**, **Previous Track** — Control media playback

### Display & Appearance

- **Toggle Dark Mode** — Switch between Light and Dark appearance
- **Sleep Displays** — Put displays to sleep immediately
- **Start Screen Saver** — Activate the macOS screen saver
- **Toggle Stage Manager** — Enable or disable Stage Manager
- **Show Desktop** — Reveal the desktop via Mission Control

### Apps, Finder & Devices

- **Extract Text** — On-device OCR powered by Apple `Vision`: press `⌘P` to
  capture a screen region or window via macOS's interactive crosshair, `⌘O` to
  open an image file, or drag and drop an image onto CmdBar; review/edit the
  extracted text and press `↩` to Paste (or `⌘↩` to Copy)
- **Processes** — Inspect running user processes (GUI apps and CLI/background
  processes, excluding CmdBar and `root`/kernel processes) with PID, memory, and
  CPU usage; sort by **Memory** (default), **CPU**, or **Name** via the inline
  dropdown (`⇥` / `⇧⇥`), press `↩` to Quit, `⌘⌫` to Force Quit, and `⌘R` to
  Refresh
- **Bluetooth Devices** — Interactive paired Bluetooth device browser showing
  connected/disconnected status, device type, and best-effort battery
  percentage; press `↩` to connect or disconnect (stays open while toggling), or
  turn Bluetooth on if powered off
- **Settings** — Search and open macOS System Settings panes and third-party
  preference panes
- **Toggle Hidden Files** — Show or hide hidden files in Finder
- **Hide All Apps Except Frontmost** / **Unhide All Hidden Apps**
- **Quit All Apps** — Quit all running apps except Finder _(confirmation
  prompt)_
- **Dismiss Notifications** — Clear visible Notification Center banners
- **Toggle Bluetooth** — Turn Bluetooth on or off
- **Eject All Disks** — Eject all removable disks and volumes
- **Open Trash** / **Empty Trash** _(confirmation prompt)_

### Power & Session

- **Keep Awake** — Prevent your Mac from sleeping indefinitely or for a preset /
  custom duration (`30m`, `1h 30m`, etc.) using native `IOKit` power assertions.
  While active, displays an automatic menu bar item (with **Stop** and
  **Extend** actions) and an active row at the top of CmdBar's root overview;
  automatically stops on manual sleep (`NSWorkspace.willSleepNotification`)
- **Lock Screen** — Lock your Mac immediately
- **Sleep** — Put your Mac to sleep
- **Log Out** _(confirmation prompt)_
- **Restart** _(confirmation prompt)_
- **Shut Down** _(confirmation prompt)_

## Shortcuts

| Shortcut   | Action                                                                                                                         |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------ |
| `↩`        | Run system command, switch audio device, toggle Bluetooth device, start/stop Keep Awake, quit process, or paste extracted text |
| `⌘↩`       | Copy extracted text without auto-pasting in **System: Extract Text**                                                           |
| `⌘P`       | Capture a screen region or window for OCR in **System: Extract Text**                                                          |
| `⌘O`       | Open an image file for OCR in **System: Extract Text**                                                                         |
| `⌘⌫`       | Stop an active Keep Awake session, or force quit the selected process in **System: Processes**                                 |
| `⌘R`       | Refresh the process list in **System: Processes**                                                                              |
| `⇥` / `⇧⇥` | Cycle sort order (**Memory**, **CPU**, **Name**) in **System: Processes**                                                      |

## Settings (`Settings → System`)

- Optional global shortcuts for **Toggle System**, **Toggle System: Audio
  Output**, **Toggle System: Audio Input**, **Toggle System: Settings**,
  **Toggle System: Bluetooth Devices**, **Toggle System: Keep Awake**, **Toggle
  System: Processes**, **Toggle System: Extract Text**, and any individual
  system command.
- **Keep Awake → Show in menu bar**: Show or hide the active Keep Awake status
  item in the menu bar (enabled by default).
- **Keep Awake → Allow display to sleep while keeping Mac awake**: Switches from
  `NoDisplaySleep` (default) to `NoIdleSleep`, allowing the display to dim and
  sleep while keeping background work running.
