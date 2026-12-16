# Calculator & Converter

Type math expressions, unit conversions, currency conversions, world clock
queries, date durations, or Unix timestamps directly in root search for instant
inline results.

## Calculator

Pure-Swift recursive-descent math evaluator supporting:

- **Arithmetic**: `+`, `-`, `*` / `×`, `/` / `÷`, `^` (exponentiation),
  parentheses, and implicit multiplication (`2(3+4)`, `2pi`)
- **Percentages**: `15% of 200`, `200 * 15%`, `100 + 20%`
- **Constants**: `pi` / `π`, `e`
- **Functions**: `sqrt`, `abs`, `round`, `floor`, `ceil`, `sin`, `cos`, `tan`,
  `log`, `ln`

## Converter

### Physical & Digital Units

Syntax: `<value><unit> to|in|as|-> <targetUnit>`

- **Length**: `1m in cm`, `10 in to cm`, `5 miles to km`
- **Mass**: `70 kg to lb`, `16 oz in g`
- **Temperature**: `72f to c`, `0 c to k`
- **Area & Volume**: `100 sqm to sqft`, `2 gal to l`
- **Speed & Fuel Efficiency**: `100 km/h to mph`, `30 mpg to L/100km`
- **Duration**: `90 min to hours`, `2 weeks to days`
- **Data**: SI decimal (`KB`, `MB`, `GB`) and IEC binary (`KiB`, `MiB`, `GiB`)
  with case-sensitive bit/byte distinction (`100Mb to MB`, `1 GiB to MiB`)
- **Energy, Power, Pressure, Angle & Frequency**: `1000 kcal to kJ`,
  `100 W to hp`, `32 psi to bar`, `180 deg to rad`, `2.4 GHz to MHz`

### Currencies

Uses lazily fetched and disk-cached ECB exchange rates from Frankfurter
(`~/Library/Application Support/CmdBar/currency-rates.json`):

- `100 usd to eur`
- `$50 in gbp`
- `€20 -> jpy`

### World Clock & Timezones (Offline)

- Current time: `time in tokyo`, `time in usa`, `time in berlin`
- Timezone conversion: `3pm nyc in berlin`, `15:00 in tokyo`

### Date Durations (Offline)

- `time until 2026-12-31`
- `days until christmas`
- `weeks until 2027-01-01`
- `time since 2020-01-01`

### Unix Timestamps & ISO Datetimes (Offline)

- Bare Unix timestamps (10/13/16/19 digits → Local + UTC): `1700000000`
- Bare ISO dates (→ Unix seconds + milliseconds): `2026-04-12T14:30:00Z`
- Current epoch: `epoch`, `unix`
- Explicit conversions: `now to ms`, `0 to utc`, `1700000000 to iso`

## Shortcuts

| Shortcut | Action                                                               |
| -------- | -------------------------------------------------------------------- |
| `↩`      | Copy and auto-paste result (when **Auto-paste on Enter** is enabled) |
| `⌘↩`     | Copy result only                                                     |
