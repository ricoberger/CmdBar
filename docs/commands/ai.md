# AI & MCP

CmdBar includes native AI Chat, Quick Actions, SQLite chat history, and a
built-in **Model Context Protocol (MCP)** client.

## Subcommands

- **AI: New Chat** — Start a streaming multi-turn conversation directly inside
  CmdBar.
- **AI: History** — Search and resume past conversations stored locally in
  `~/Library/Application Support/CmdBar/ai-chats.sqlite`.
- **Quick Actions** — Run single-turn transformations on text:
  - Built-in: **Fix Grammar**, **Rewrite**, **Summarize**
  - Custom: Create unlimited custom Quick Actions with custom prompts and
    optional global shortcuts
  - Optionally pre-fills selected text from the frontmost app via Accessibility
    (`AXSelectedText`)
- **Ask AI (Root Search Fallback)** — When enabled, queries with no local
  matches offer an **Ask AI** fallback row.

## Supported Providers

- **Apple Intelligence** (on-device via Apple's `FoundationModels` framework)
- **OpenAI**
- **Anthropic**
- **Google Gemini**
- **OpenRouter**
- **Custom OpenAI-compatible endpoints** (e.g. Ollama, LM Studio, vLLM, or
  self-hosted gateways)

API keys are stored securely in the macOS Keychain and are never exported in
Settings backups.

## File & Image Attachments

AI Chat supports attaching up to **5 files or images** per message:

- **How to attach**:
  - Press **`⌘O`** to open the macOS file picker.
  - Press **`⌘V`** to paste files copied in Finder or a screenshot/image from
    the clipboard (plain text paste continues to work normally).
  - **Drag & drop** files or images directly onto the CmdBar panel.
- **Supported formats**:
  - **Text, code, Markdown, JSON, YAML, CSV, RTF, and PDF**: Extracted locally
    (using `Foundation` and `PDFKit`), gracefully truncated to fit the active
    model's context budget (`80,000` characters for HTTP models, `8,000` for
    Apple Intelligence) with a **Truncated** indicator when trimmed. Scanned
    image-only PDFs with no text layer are rejected with an inline error.
  - **Images** (`PNG`, `JPEG`, `WebP`, `HEIC`, screenshots): Auto-downscaled to
    at most `2048px` on the longest edge and sent inline as base64 to HTTP
    models (OpenAI, Gemini, Anthropic, OpenRouter, custom endpoints). Apple
    Intelligence is text-only; staging an image while Apple Intelligence is
    selected shows a warning until you remove the image or press `⇥` to switch
    models.
- **Persistence**: Attachments are persisted alongside messages in
  `ai-chats.sqlite` (`message_attachments`) so reopening a chat from **AI:
  History** retains full context, and are automatically deleted when
  conversations are deleted or pruned.

## MCP Servers

CmdBar ships with a zero-dependency **Model Context Protocol (MCP)** client so
HTTP chat models can automatically discover and call external tools during a
chat turn:

- Supports both local **`stdio`** servers and remote **Streamable HTTP**
  servers.
- Configure servers, headers/environment variables, and run **Test Connection**
  under **Settings → AI → MCP Servers**.
- Secrets are stored in the macOS Keychain (excluded from Settings exports).
- Tool calls run in a bounded in-turn loop (up to 10 rounds), with compact tool
  activity rows persisted in chat history and automatic idle shutdown for
  `stdio` servers after 10 minutes.

## Shortcuts

| Context           | Shortcut   | Action                                       |
| ----------------- | ---------- | -------------------------------------------- |
| **AI Chat**       | `↩`        | Send message (works with attachments alone)  |
| **AI Chat**       | `⇧↩`       | Insert newline                               |
| **AI Chat**       | `⌘O`       | Attach files                                 |
| **AI Chat**       | `⌘V`       | Paste text, copied Finder files, or an image |
| **AI Chat**       | `⌘↩`       | Copy last assistant reply                    |
| **AI Chat**       | `⇥` / `⇧⇥` | Cycle available models                       |
| **Quick Actions** | `↩`        | Run action, or replace/auto-paste result     |
| **Quick Actions** | `⌘↩`       | Copy result only                             |
| **AI History**    | `↩`        | Open saved conversation                      |
| **AI History**    | `⌘⌫`       | Delete saved conversation                    |

## Settings (`Settings → AI`)

- Enable/disable AI and **Show as search fallback**
- Global shortcuts for **AI: New Chat**, **AI: History**, and individual Quick
  Actions
- Separate default models for **Chat** and **Quick Actions**
- API connections, custom System Prompt (for HTTP connections), MCP Servers, and
  conversation history retention
