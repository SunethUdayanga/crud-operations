# Cursor Companion Protocol (LAN)

WebSocket URL: `ws://<laptop-ip>:<port>/ws`  
HTTP health: `GET http://<laptop-ip>:<port>/health`  
Pair info: `GET http://<laptop-ip>:<port>/pair`

All WebSocket messages are JSON objects with `type` and optional `id` for request/response correlation.

## Auth

1. Client connects to `/ws`.
2. Client sends `{ "type": "auth", "pin": "123456" }`.
3. Server replies `{ "type": "auth.ok", "token": "..." }` or `{ "type": "auth.fail", "error": "..." }`.
4. Later reconnects may use `{ "type": "auth", "token": "..." }`.

## Server → Client (push)

| type | payload |
|------|---------|
| `status` | Live IDE snapshot (workspace, file, selection, dirty count, git branch) |
| `event` | `{ "level", "message", "at" }` activity log line |
| `prompt.result` | `{ "ok", "error?" }` after a prompt send |

## Client → Server

| type | payload |
|------|---------|
| `auth` | `{ "pin"? , "token"? }` |
| `status.get` | request fresh status |
| `prompt.send` | `{ "text", "submit": true\|false }` → Agent chat |
| `editor.insert` | `{ "text" }` insert at cursor |
| `command.run` | `{ "command": "workbench.action.files.saveAll" }` |
| `clipboard.set` | `{ "text" }` |