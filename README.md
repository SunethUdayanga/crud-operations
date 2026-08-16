# Cursor Companion (Flutter + LAN)

Control and monitor **Cursor IDE on your laptop** from a **Flutter phone app** on the same Wi‑Fi / LAN.

```
Phone (Flutter)  --WebSocket ws://IP:8765/ws-->  Cursor Extension (bridge)
                                                      |
                                                      v
                                                 Cursor IDE APIs
```

## What’s included

| Folder | Role |
|--------|------|
| `extension/` | Cursor / VS Code extension — LAN WebSocket server, PIN auth, IDE status + prompt injection |
| `mobile/` | Flutter app — connect, live status, send Agent prompts, insert text, quick actions |
| `shared/protocol.md` | Message protocol reference |

### Phone can

- See workspace, active file, language, git branch, selection preview, unsaved count
- Send a prompt into a new Cursor Agent chat (clipboard paste workaround)
- Insert text at the laptop cursor
- Run a small allow-listed set of commands (save all, new agent chat, toggle terminal)

### Limits (honest)

Cursor has **no official remote Agent API**. Prompt send uses `composer.newAgentChat` + clipboard paste. Auto-submit is best-effort and may need a tap on the laptop depending on Cursor version. Full Agent conversation streaming would need CDP scraping (like commercial tools such as CursorRemote); this project stays on the supported extension API surface.

## Setup — laptop (extension)

```bash
cd extension
npm install
npm run compile
npx vsce package --allow-missing-repository
```

In Cursor:

1. **Extensions → … → Install from VSIX…** → pick `cursor-lan-companion-0.1.0.vsix`
2. Reload Cursor
3. Status bar shows **Companion :8765** (auto-start is on by default)
4. Command Palette → **Cursor Companion: Show Pairing Info** → note **PIN** and **LAN IP**

Allow inbound TCP **8765** on the laptop firewall if needed.

Settings (Cursor):

- `cursorCompanion.port` (default `8765`)
- `cursorCompanion.host` (`0.0.0.0` for LAN)
- `cursorCompanion.autoStart`
- `cursorCompanion.autoSubmit`

## Setup — phone (Flutter)

```bash
cd mobile
flutter pub get
flutter run
```

On the connect screen enter:

- Laptop LAN IP (e.g. `192.168.1.20`)
- Port `8765`
- PIN from Cursor pairing dialog

Phone and laptop must be on the **same LAN**. Android cleartext (`ws://`) is enabled for local use.

## Security

- PIN required before any control messages
- After first successful pair, a session token is stored on the phone
- **Regenerate PIN** from the Command Palette if the phone is lost
- Bind stays on your LAN only; do not port-forward to the public internet

## Develop

```bash
# Extension watch compile
cd extension && npm run watch

# Flutter
cd mobile && flutter run
```
