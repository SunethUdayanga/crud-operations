import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/companion_client.dart';
import '../theme/companion_theme.dart';

class MonitorScreen extends StatefulWidget {
  const MonitorScreen({
    super.key,
    required this.client,
    required this.onDisconnect,
  });

  final CompanionClient client;
  final VoidCallback onDisconnect;

  @override
  State<MonitorScreen> createState() => _MonitorScreenState();
}

class _MonitorScreenState extends State<MonitorScreen> {
  final _prompt = TextEditingController();
  final _insert = TextEditingController();
  bool _sending = false;
  bool _submit = true;

  @override
  void initState() {
    super.initState();
    widget.client.addListener(_tick);
  }

  void _tick() => setState(() {});

  @override
  void dispose() {
    widget.client.removeListener(_tick);
    _prompt.dispose();
    _insert.dispose();
    super.dispose();
  }

  Future<void> _sendPrompt() async {
    final text = _prompt.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await widget.client.sendPrompt(text, submit: _submit);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Prompt sent to Cursor Agent')),
        );
        _prompt.clear();
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$err')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _insertText() async {
    final text = _insert.text;
    if (text.isEmpty) return;
    try {
      await widget.client.insertAtCursor(text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Inserted at cursor')),
        );
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$err')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.client.status;
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFEAF4F2), Color(0xFFF7F1EA)],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Cursor Companion',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: CompanionTheme.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: () => widget.client.refreshStatus(),
                    icon: const Icon(Icons.refresh),
                  ),
                  IconButton(
                    tooltip: 'Disconnect',
                    onPressed: () async {
                      await widget.client.disconnect();
                      widget.onDisconnect();
                    },
                    icon: const Icon(Icons.link_off),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                status == null
                    ? 'Waiting for IDE status…'
                    : '${status.laptopName} · ${status.workspaceName ?? 'No workspace'}',
                style: GoogleFonts.literata(
                  color: CompanionTheme.ink.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 18),
              _StatusBlock(
                file: status?.activeFileName ?? '—',
                language: status?.languageId,
                branch: status?.gitBranch,
                dirty: status?.dirtyCount ?? 0,
                selection: status?.selectionPreview,
              ),
              const SizedBox(height: 22),
              Text(
                'Send to Agent',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _prompt,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  hintText: 'Describe what Cursor should do…',
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Switch(
                    value: _submit,
                    activeTrackColor: CompanionTheme.lagoon,
                    onChanged: (v) => setState(() => _submit = v),
                  ),
                  const Text('Try auto-submit'),
                  const Spacer(),
                  FilledButton(
                    onPressed: _sending ? null : _sendPrompt,
                    child: Text(_sending ? 'Sending…' : 'Send prompt'),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                'Insert at cursor',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _insert,
                decoration: const InputDecoration(hintText: 'Text to insert'),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  onPressed: _insertText,
                  child: const Text('Insert'),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Quick actions',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ActionChip(
                    label: 'Save all',
                    onTap: () => widget.client
                        .runCommand('workbench.action.files.saveAll'),
                  ),
                  _ActionChip(
                    label: 'New Agent chat',
                    onTap: () =>
                        widget.client.runCommand('composer.newAgentChat'),
                  ),
                  _ActionChip(
                    label: 'Toggle terminal',
                    onTap: () => widget.client
                        .runCommand('workbench.action.terminal.toggleTerminal'),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                'Activity',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              ...widget.client.events.take(8).map(
                    (e) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        '• ${e.message}',
                        style: GoogleFonts.literata(
                          fontSize: 13,
                          color: CompanionTheme.ink.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBlock extends StatelessWidget {
  const _StatusBlock({
    required this.file,
    required this.language,
    required this.branch,
    required this.dirty,
    required this.selection,
  });

  final String file;
  final String? language;
  final String? branch;
  final int dirty;
  final String? selection;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xFF1F6F78), Color(0xFF163B45)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              file,
              style: GoogleFonts.spaceGrotesk(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              [
                if (language != null) language!,
                if (branch != null) 'git:$branch',
                if (dirty > 0) '$dirty unsaved',
              ].join('  ·  '),
              style: GoogleFonts.literata(
                color: Colors.white.withValues(alpha: 0.82),
                fontSize: 13,
              ),
            ),
            if (selection != null && selection!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                selection!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.literata(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({required this.label, required this.onTap});

  final String label;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label),
      onPressed: () async {
        try {
          await onTap();
        } catch (err) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('$err')),
            );
          }
        }
      },
    );
  }
}