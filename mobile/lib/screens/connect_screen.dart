import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/companion_client.dart';
import '../theme/companion_theme.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key, required this.client, required this.onConnected});

  final CompanionClient client;
  final VoidCallback onConnected;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _host;
  late final TextEditingController _port;
  late final TextEditingController _pin;
  late final AnimationController _pulse;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _host = TextEditingController(text: widget.client.host);
    _port = TextEditingController(text: '${widget.client.port}');
    _pin = TextEditingController(text: widget.client.pin);
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    widget.client.addListener(_onClient);
  }

  void _onClient() {
    if (widget.client.phase == ConnectionPhase.ready && mounted) {
      widget.onConnected();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.client.removeListener(_onClient);
    _pulse.dispose();
    _host.dispose();
    _port.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    setState(() => _busy = true);
    FocusScope.of(context).unfocus();
    try {
      await widget.client.connect(
        host: _host.text.trim(),
        port: int.tryParse(_port.text.trim()) ?? 8765,
        pin: _pin.text.trim(),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFEAF4F2),
                Color(0xFFD7E8E4),
                Color(0xFFF3E6DC),
              ],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FadeTransition(
                    opacity: Tween(begin: 0.72, end: 1.0).animate(_pulse),
                    child: Text(
                      'Cursor\nCompanion',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 42,
                        height: 1.05,
                        fontWeight: FontWeight.w700,
                        color: CompanionTheme.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Watch your laptop IDE and send Agent prompts from the same Wi‑Fi.',
                    style: GoogleFonts.literata(
                      fontSize: 16,
                      height: 1.4,
                      color: CompanionTheme.ink.withValues(alpha: 0.72),
                    ),
                  ),
                  const Spacer(),
                  TextField(
                    controller: _host,
                    decoration: const InputDecoration(
                      labelText: 'Laptop IP',
                      hintText: '192.168.1.20',
                    ),
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _port,
                          decoration: const InputDecoration(labelText: 'Port'),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _pin,
                          decoration: const InputDecoration(labelText: 'PIN'),
                          keyboardType: TextInputType.number,
                          obscureText: true,
                        ),
                      ),
                    ],
                  ),
                  if (widget.client.errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      widget.client.errorMessage!,
                      style: TextStyle(color: Colors.red.shade700, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _connect,
                      child: Text(_busy ? 'Connecting…' : 'Connect on LAN'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'In Cursor: Command Palette → “Cursor Companion: Show Pairing Info”',
                    style: GoogleFonts.literata(
                      fontSize: 12,
                      color: CompanionTheme.ink.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}