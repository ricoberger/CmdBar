# Maps

Search places, addresses, and points of interest, calculate travel times and
routes between any origin and destination, preview results on an inline Apple
Maps view, and expose Maps tools to AI Chat.

## Features

- **Native Apple `MapKit` Integration**: Zero API keys and zero third-party
  dependencies.
- **Places Mode**: Debounced search for places, addresses, POIs, and `lat, lon`
  coordinates with a split-pane inline Apple Maps preview showing the pin,
  formatted address, category, distance (when Location Services is granted),
  phone number, website, and coordinates.
- **Directions Mode**: Calculate travel time, distance (in your macOS locale
  units), arrival estimate, advisories/tolls, and selectable alternate routes
  between any origin and destination across **Driving**, **Walking**,
  **Transit** (ETA and departure/arrival schedule), and **Cycling**, complete
  with an inline route polyline preview and place autocomplete.
- **Optional Current Location**: Pure A→B queries and place searches require no
  permissions. Granting macOS **Location Services** enables nearby search
  biasing, distances, and defaulting Origin to **Current Location**.
- **AI Built-in Tools**: Opt-in read-only tools (`search_places`,
  `get_directions`, `get_current_location`) under **Settings → AI → Built-in
  Tools → Maps**.

## Shortcuts

### Places Mode

| Shortcut   | Action                                       |
| ---------- | -------------------------------------------- |
| `↩`        | Open selected place in Apple Maps            |
| `⌘↩`       | Copy formatted address                       |
| `⌘D`       | Get directions to selected place             |
| `⇥` / `⇧⇥` | Switch between **Places** and **Directions** |
| `⎋`        | Return to root                               |

### Directions Mode

| Shortcut    | Action                                                                      |
| ----------- | --------------------------------------------------------------------------- |
| `↩`         | Select highlighted suggestion, calculate route, or open route in Apple Maps |
| `⌘↩`        | Copy route summary (origin, destination, ETA, distance, mode)               |
| `↑` / `↓`   | Navigate autocomplete suggestions, or switch **Origin** / **Destination**   |
| `⇥` / `⇧⇥`  | Switch between **Places** and **Directions**                                |
| `⌘S`        | Swap **Origin** and **Destination**                                         |
| `⌘1` – `⌘4` | Switch transport mode (**Driving**, **Walking**, **Transit**, **Cycling**)  |
| `⎋`         | Dismiss autocomplete suggestions, or return to Places / root                |

## Permissions & Settings

- **Permissions**: **Location** (optional, managed under **Settings → General →
  Permissions**). Only required for nearby biasing, distance badges, and using
  **Current Location** as an origin or via AI's `get_current_location`.
- **Settings (`Settings → Maps`)**: Enable/disable Maps, optional global
  shortcut (**Toggle Maps**), **Default View** (**Places** or **Directions**),
  and **Default Transport** (**Driving**, **Walking**, **Transit**, or
  **Cycling**).
