import * as http from "http";
import { WebSocketServer, WebSocket } from "ws";
import * as vscode from "vscode";
import {
  IdeStatus,
  collectStatus,
  generatePin,
  generateToken,
  insertAtCursor,
  lanAddresses,
  sendPromptToAgent,
} from "./ide";

type Json = Record<string, unknown>;

interface ClientState {
  authenticated: boolean;
}

export class CompanionServer {
  private server: http.Server | null = null;
  private wss: WebSocketServer | null = null;
  private pin: string;
  private token: string;
  private port: number;
  private host: string;
  private statusTimer: NodeJS.Timeout | null = null;
  private lastStatus: IdeStatus | null = null;
  private readonly clients = new Map<WebSocket, ClientState>();

  constructor(
    private readonly context: vscode.ExtensionContext,
    private readonly onEvent: (message: string) => void
  ) {
    this.pin = context.globalState.get<string>("cursorCompanion.pin") ?? generatePin();
    this.token = context.globalState.get<string>("cursorCompanion.token") ?? generateToken();
    void context.globalState.update("cursorCompanion.pin", this.pin);
    void context.globalState.update("cursorCompanion.token", this.token);

    const cfg = vscode.workspace.getConfiguration("cursorCompanion");
    this.port = cfg.get<number>("port", 8765);
    this.host = cfg.get<string>("host", "0.0.0.0");
  }

  get pairingInfo() {
    return {
      pin: this.pin,
      port: this.port,
      host: this.host,
      addresses: lanAddresses(),
      tokenHint: `${this.token.slice(0, 6)}…`,
    };
  }

  async start(): Promise<void> {
    if (this.server) return;

    const cfg = vscode.workspace.getConfiguration("cursorCompanion");
    this.port = cfg.get<number>("port", 8765);
    this.host = cfg.get<string>("host", "0.0.0.0");

    this.server = http.createServer((req, res) => {
      void this.handleHttp(req, res);
    });

    this.wss = new WebSocketServer({ server: this.server, path: "/ws" });
    this.wss.on("connection", (socket) => this.handleConnection(socket));

    await new Promise<void>((resolve, reject) => {
      this.server!.once("error", reject);
      this.server!.listen(this.port, this.host, () => resolve());
    });

    this.statusTimer = setInterval(() => {
      void this.broadcastStatus();
    }, 1500);

    this.onEvent(`LAN server listening on ${this.host}:${this.port}`);
    await this.broadcastStatus(true);
  }

  async stop(): Promise<void> {
    if (this.statusTimer) {
      clearInterval(this.statusTimer);
      this.statusTimer = null;
    }
    for (const socket of this.clients.keys()) {
      socket.close();
    }
    this.clients.clear();

    await new Promise<void>((resolve) => {
      this.wss?.close(() => resolve());
    });
    this.wss = null;

    await new Promise<void>((resolve) => {
      if (!this.server) return resolve();
      this.server.close(() => resolve());
    });
    this.server = null;
    this.onEvent("LAN server stopped");
  }

  regeneratePin(): string {
    this.pin = generatePin();
    this.token = generateToken();
    void this.context.globalState.update("cursorCompanion.pin", this.pin);
    void this.context.globalState.update("cursorCompanion.token", this.token);
    for (const [socket] of this.clients) {
      socket.close(4001, "PIN rotated");
    }
    this.clients.clear();
    this.onEvent("PIN regenerated — phone must re-pair");
    return this.pin;
  }

  private async handleHttp(
    req: http.IncomingMessage,
    res: http.ServerResponse
  ): Promise<void> {
    const url = req.url ?? "/";
    res.setHeader("Access-Control-Allow-Origin", "*");
    res.setHeader("Content-Type", "application/json");

    if (url.startsWith("/health")) {
      res.end(JSON.stringify({ ok: true, service: "cursor-lan-companion" }));
      return;
    }

    if (url.startsWith("/pair")) {
      const info = this.pairingInfo;
      res.end(
        JSON.stringify({
          name: "Cursor LAN Companion",
          port: info.port,
          addresses: info.addresses,
          pinRequired: true,
          // PIN intentionally omitted from unauthenticated HTTP for safety.
          // Show it only inside Cursor via the pairing command / status bar.
        })
      );
      return;
    }

    if (url.startsWith("/status")) {
      const status = await collectStatus(this.port);
      this.lastStatus = status;
      res.end(JSON.stringify(status));
      return;
    }

    res.statusCode = 404;
    res.end(JSON.stringify({ error: "not found" }));
  }

  private handleConnection(socket: WebSocket): void {
    this.clients.set(socket, { authenticated: false });
    this.send(socket, { type: "hello", message: "Authenticate with PIN" });

    socket.on("message", (raw) => {
      void this.onMessage(socket, raw.toString());
    });

    socket.on("close", () => {
      this.clients.delete(socket);
    });
  }

  private async onMessage(socket: WebSocket, raw: string): Promise<void> {
    let msg: Json;
    try {
      msg = JSON.parse(raw) as Json;
    } catch {
      this.send(socket, { type: "error", error: "Invalid JSON" });
      return;
    }

    const type = String(msg.type ?? "");
    const id = msg.id;

    if (type === "auth") {
      const pin = typeof msg.pin === "string" ? msg.pin : "";
      const token = typeof msg.token === "string" ? msg.token : "";
      const ok = (pin && pin === this.pin) || (token && token === this.token);
      if (!ok) {
        this.send(socket, { type: "auth.fail", id, error: "Invalid PIN or token" });
        socket.close(4003, "auth failed");
        return;
      }
      this.clients.set(socket, { authenticated: true });
      this.send(socket, { type: "auth.ok", id, token: this.token });
      this.onEvent("Phone paired");
      await this.sendStatusTo(socket);
      return;
    }

    const state = this.clients.get(socket);
    if (!state?.authenticated) {
      this.send(socket, { type: "error", id, error: "Not authenticated" });
      return;
    }

    try {
      switch (type) {
        case "status.get":
          await this.sendStatusTo(socket);
          break;
        case "prompt.send": {
          const text = String(msg.text ?? "").trim();
          if (!text) throw new Error("Prompt text is empty");
          const submit = Boolean(msg.submit);
          const autoSubmitConfig = vscode.workspace
            .getConfiguration("cursorCompanion")
            .get<boolean>("autoSubmit", false);
          await sendPromptToAgent(text, { submit, autoSubmitConfig });
          this.send(socket, { type: "prompt.result", id, ok: true });
          this.onEvent(`Prompt received (${text.length} chars)`);
          await this.broadcastStatus(true);
          break;
        }
        case "editor.insert": {
          const text = String(msg.text ?? "");
          await insertAtCursor(text);
          this.send(socket, { type: "ok", id });
          this.onEvent("Inserted text at cursor");
          await this.broadcastStatus(true);
          break;
        }
        case "clipboard.set": {
          await vscode.env.clipboard.writeText(String(msg.text ?? ""));
          this.send(socket, { type: "ok", id });
          break;
        }
        case "command.run": {
          const command = String(msg.command ?? "");
          if (!command) throw new Error("Missing command");
          const allow = [
            "workbench.action.files.saveAll",
            "workbench.action.terminal.toggleTerminal",
            "workbench.action.showCommands",
            "composer.newAgentChat",
            "aichat.newchataction",
          ];
          if (!allow.includes(command)) {
            throw new Error(`Command not allowed: ${command}`);
          }
          await vscode.commands.executeCommand(command);
          this.send(socket, { type: "ok", id });
          this.onEvent(`Ran ${command}`);
          break;
        }
        default:
          this.send(socket, { type: "error", id, error: `Unknown type: ${type}` });
      }
    } catch (err) {
      const error = err instanceof Error ? err.message : String(err);
      this.send(socket, { type: "error", id, error });
      this.onEvent(`Error: ${error}`);
    }
  }

  private async sendStatusTo(socket: WebSocket): Promise<void> {
    const status = await collectStatus(this.port);
    this.lastStatus = status;
    this.send(socket, { type: "status", status });
  }

  private async broadcastStatus(force = false): Promise<void> {
    const status = await collectStatus(this.port);
    const changed =
      force ||
      !this.lastStatus ||
      JSON.stringify(status) !== JSON.stringify({ ...this.lastStatus, updatedAt: status.updatedAt });
    this.lastStatus = status;
    if (!changed) return;

    for (const [socket, state] of this.clients) {
      if (state.authenticated && socket.readyState === WebSocket.OPEN) {
        this.send(socket, { type: "status", status });
      }
    }
  }

  private send(socket: WebSocket, payload: Json): void {
    if (socket.readyState === WebSocket.OPEN) {
      socket.send(JSON.stringify(payload));
    }
  }

  broadcastEvent(message: string, level: "info" | "warn" | "error" = "info"): void {
    const payload = {
      type: "event",
      level,
      message,
      at: new Date().toISOString(),
    };
    for (const [socket, state] of this.clients) {
      if (state.authenticated && socket.readyState === WebSocket.OPEN) {
        this.send(socket, payload);
      }
    }
  }
}