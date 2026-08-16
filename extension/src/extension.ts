import * as vscode from "vscode";
import { CompanionServer } from "./server";

let server: CompanionServer | null = null;
let statusBar: vscode.StatusBarItem;

export async function activate(context: vscode.ExtensionContext): Promise<void> {
  statusBar = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Right, 100);
  statusBar.command = "cursorCompanion.showPairing";
  statusBar.text = "$(radio-tower) Companion Off";
  statusBar.show();
  context.subscriptions.push(statusBar);

  const pushEvent = (message: string) => {
    server?.broadcastEvent(message);
    console.log(`[Cursor Companion] ${message}`);
  };

  server = new CompanionServer(context, pushEvent);

  context.subscriptions.push(
    vscode.commands.registerCommand("cursorCompanion.start", async () => {
      try {
        await server!.start();
        updateStatusBar(true);
        await showPairing();
      } catch (err) {
        const msg = err instanceof Error ? err.message : String(err);
        vscode.window.showErrorMessage(`Companion failed to start: ${msg}`);
      }
    }),
    vscode.commands.registerCommand("cursorCompanion.stop", async () => {
      await server!.stop();
      updateStatusBar(false);
    }),
    vscode.commands.registerCommand("cursorCompanion.showPairing", async () => {
      await showPairing();
    }),
    vscode.commands.registerCommand("cursorCompanion.regeneratePin", async () => {
      const pin = server!.regeneratePin();
      vscode.window.showInformationMessage(`New PIN: ${pin}`);
      await showPairing();
    })
  );

  const autoStart = vscode.workspace
    .getConfiguration("cursorCompanion")
    .get<boolean>("autoStart", true);
  if (autoStart) {
    try {
      await server.start();
      updateStatusBar(true);
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      vscode.window.showWarningMessage(`Companion auto-start failed: ${msg}`);
      updateStatusBar(false);
    }
  }
}

export async function deactivate(): Promise<void> {
  await server?.stop();
}

function updateStatusBar(running: boolean): void {
  if (!server) return;
  if (running) {
    const info = server.pairingInfo;
    const ip = info.addresses[0] ?? "localhost";
    statusBar.text = `$(radio-tower) Companion :${info.port}`;
    statusBar.tooltip = `PIN ${info.pin} · ws://${ip}:${info.port}/ws`;
  } else {
    statusBar.text = "$(radio-tower) Companion Off";
    statusBar.tooltip = "Start Cursor LAN Companion";
  }
}

async function showPairing(): Promise<void> {
  if (!server) return;
  const info = server.pairingInfo;
  const lines = [
    `PIN: ${info.pin}`,
    `Port: ${info.port}`,
    "",
    "Connect from the Flutter app using one of these LAN IPs:",
    ...(info.addresses.length
      ? info.addresses.map((ip) => `  ws://${ip}:${info.port}/ws`)
      : ["  (no LAN IPv4 found — check Wi‑Fi)"]),
    "",
    "Phone and laptop must be on the same network.",
  ];
  const pick = await vscode.window.showInformationMessage(
    lines.join("\n"),
    { modal: true },
    "Copy first URL",
    "Regenerate PIN"
  );
  if (pick === "Copy first URL" && info.addresses[0]) {
    await vscode.env.clipboard.writeText(`ws://${info.addresses[0]}:${info.port}/ws`);
  }
  if (pick === "Regenerate PIN") {
    await vscode.commands.executeCommand("cursorCompanion.regeneratePin");
  }
}