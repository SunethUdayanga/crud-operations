import * as vscode from "vscode";
import * as os from "os";
import * as crypto from "crypto";

export interface IdeStatus {
  connected: boolean;
  workspaceName: string | null;
  workspacePath: string | null;
  activeFile: string | null;
  languageId: string | null;
  selectionPreview: string | null;
  dirtyCount: number;
  openEditors: number;
  gitBranch: string | null;
  laptopName: string;
  port: number;
  lanAddresses: string[];
  updatedAt: string;
}

export function lanAddresses(): string[] {
  const nets = os.networkInterfaces();
  const addrs: string[] = [];
  for (const entries of Object.values(nets)) {
    if (!entries) continue;
    for (const entry of entries) {
      if (entry.family === "IPv4" && !entry.internal) {
        addrs.push(entry.address);
      }
    }
  }
  return addrs;
}

export function generatePin(): string {
  return String(crypto.randomInt(100000, 999999));
}

export function generateToken(): string {
  return crypto.randomBytes(24).toString("hex");
}

export async function collectStatus(port: number): Promise<IdeStatus> {
  const folders = vscode.workspace.workspaceFolders;
  const editor = vscode.window.activeTextEditor;
  const dirtyCount = vscode.workspace.textDocuments.filter((d) => d.isDirty).length;
  const openEditors = vscode.window.visibleTextEditors.length;

  let selectionPreview: string | null = null;
  if (editor && !editor.selection.isEmpty) {
    const text = editor.document.getText(editor.selection);
    selectionPreview = text.length > 160 ? `${text.slice(0, 160)}…` : text;
  }

  return {
    connected: true,
    workspaceName: folders?.[0]?.name ?? null,
    workspacePath: folders?.[0]?.uri.fsPath ?? null,
    activeFile: editor?.document.uri.fsPath ?? null,
    languageId: editor?.document.languageId ?? null,
    selectionPreview,
    dirtyCount,
    openEditors,
    gitBranch: await readGitBranch(),
    laptopName: os.hostname(),
    port,
    lanAddresses: lanAddresses(),
    updatedAt: new Date().toISOString(),
  };
}

async function readGitBranch(): Promise<string | null> {
  try {
    const ext = vscode.extensions.getExtension("vscode.git");
    if (!ext) return null;
    if (!ext.isActive) await ext.activate();
    const api = ext.exports?.getAPI?.(1);
    const repo = api?.repositories?.[0];
    return repo?.state?.HEAD?.name ?? null;
  } catch {
    return null;
  }
}

export async function sendPromptToAgent(
  text: string,
  options: { submit: boolean; autoSubmitConfig: boolean }
): Promise<void> {
  const previous = await vscode.env.clipboard.readText();
  try {
    await vscode.env.clipboard.writeText(text);
    try {
      await vscode.commands.executeCommand("composer.newAgentChat");
    } catch {
      await vscode.commands.executeCommand("aichat.newchataction");
    }
    await sleep(180);
    await vscode.commands.executeCommand("editor.action.clipboardPasteAction");

    const shouldSubmit = options.submit || options.autoSubmitConfig;
    if (shouldSubmit) {
      await sleep(120);
      for (const cmd of [
        "composer.startComposerPrompt",
        "composer.startGeneration",
        "workbench.action.chat.submit",
      ]) {
        try {
          await vscode.commands.executeCommand(cmd);
          break;
        } catch {
          // try next known command id
        }
      }
    }
  } finally {
    await sleep(80);
    await vscode.env.clipboard.writeText(previous);
  }
}

export async function insertAtCursor(text: string): Promise<void> {
  const editor = vscode.window.activeTextEditor;
  if (!editor) {
    throw new Error("No active editor");
  }
  await editor.edit((builder) => {
    builder.insert(editor.selection.active, text);
  });
}

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}