# Dictation

On-device speech-to-text powered by Apple's `SpeechAnalyzer` /
`SpeechTranscriber` and `AssetInventory` frameworks (macOS 26+).

## Features

- **100% On-Device**: Runs locally using downloadable Apple speech models with
  no audio leaving your Mac.
- **Live Waveform & Streaming Preview**: Full-width live audio waveform, elapsed
  timer (5-minute safety cap), and real-time transcript directly inside CmdBar.
- **Bluetooth-Friendly Audio Capture**: Uses input-only `AVCaptureSession` to
  avoid duplex audio dropouts on Bluetooth headsets, with optional automatic
  output muting while recording.
- **Clipboard-Safe Auto-Paste**: Pressing `↩` pastes the transcript into the
  previous app while temporarily preserving and restoring your existing
  clipboard (and without adding the dictated text to Clipboard history).
- **Quick Switch Languages**: Configure multiple languages and cycle through
  them on the fly with `⇥` / `⇧⇥`.

## Shortcuts

| Shortcut   | Action                                                       |
| ---------- | ------------------------------------------------------------ |
| `↩`        | Stop & auto-paste transcript (preserving previous clipboard) |
| `⌘↩`       | Stop & copy transcript only                                  |
| `⇥` / `⇧⇥` | Cycle Quick Switch languages                                 |
| `⌘R`       | Restart recording                                            |

## Permissions & Settings

- **Permissions**: Requires **Microphone** and **Speech Recognition**
  (**Settings → General → Permissions**).
- **Settings (`Settings → Dictation`)**: Optional global shortcut (**Toggle
  Dictation**), selectable microphone, **Default Language**, **Mute output while
  recording**, **Quick Switch Languages**, and on-demand **Speech Models**
  downloads.
