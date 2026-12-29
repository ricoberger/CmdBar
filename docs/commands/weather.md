# Weather

View current weather conditions, 24-hour hourly forecasts, and 7-day forecasts
for your current location, saved cities, or any city worldwide powered by
[Open-Meteo](https://open-meteo.com/) with local disk caching.

## Features

- **Current Location & Saved Cities**: When macOS Location Services is granted,
  your current location appears automatically at the top of the list alongside
  your saved locations. Location Services is optional—you can always search for
  and save cities manually.
- **Worldwide City Search**: Type any city name to search Open-Meteo’s geocoding
  database and inspect its forecast immediately.
- **Detailed Forecast View**: Displays current temperature, condition icon and
  description, Feels Like, today’s High/Low, local time, a horizontally
  scrollable **24-hour** hourly strip, a **7-day** forecast with relative
  temperature range bars, and compact tiles for **Wind**, **Humidity**, **UV
  Index**, and **Sunrise / Sunset**.
- **Optional Menu Bar Item**: Enable **Show in menu bar** in **Settings →
  Weather** to display the current condition icon and temperature for your
  current location (or first saved location) in the macOS menu bar with a
  30-minute background refresh.
- **AI Built-in Tools**: Opt-in read-only tools (`get_weather`,
  `list_saved_locations`) available to HTTP AI chat models when enabled under
  **Settings → AI → Built-in Tools**.

## Shortcuts

| Context                | Shortcut | Action                         |
| ---------------------- | -------- | ------------------------------ |
| **Locations / Search** | `↩`      | View forecast details          |
| **Locations / Search** | `⌘↩`     | Copy weather summary           |
| **Locations / Search** | `⌘S`     | Save or remove location        |
| **Locations / Search** | `⌘R`     | Refresh weather forecasts      |
| **Weather Details**    | `↩`      | Open location in Apple Weather |
| **Weather Details**    | `⌘↩`     | Copy weather summary           |
| **Weather Details**    | `⌘S`     | Save or remove location        |
| **Weather Details**    | `⌘R`     | Refresh forecast               |
| **Weather Details**    | `⎋`      | Return to locations list       |

## Settings (`Settings → Weather`)

- **Enable Weather** toggle
- Optional global shortcut (**Toggle Weather**)
- **Units**: `System` (follows macOS measurement system), `Metric (°C, km/h)`,
  or `Imperial (°F, mph)`
- **Show in menu bar** toggle (off by default)
- Search, add, reorder, remove, or reset **Saved Locations**
