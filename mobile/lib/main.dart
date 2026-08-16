import 'package:flutter/material.dart';

import 'screens/connect_screen.dart';
import 'screens/monitor_screen.dart';
import 'services/companion_client.dart';
import 'theme/companion_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CursorCompanionApp());
}

class CursorCompanionApp extends StatefulWidget {
  const CursorCompanionApp({super.key});

  @override
  State<CursorCompanionApp> createState() => _CursorCompanionAppState();
}

class _CursorCompanionAppState extends State<CursorCompanionApp> {
  final CompanionClient _client = CompanionClient();
  bool _ready = false;
  bool _showMonitor = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await _client.loadSaved();
    if (mounted) setState(() => _ready = true);
  }

  @override
  void dispose() {
    _client.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cursor Companion',
      debugShowCheckedModeBanner: false,
      theme: CompanionTheme.light(),
      home: !_ready
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: _showMonitor
                  ? MonitorScreen(
                      key: const ValueKey('monitor'),
                      client: _client,
                      onDisconnect: () => setState(() => _showMonitor = false),
                    )
                  : ConnectScreen(
                      key: const ValueKey('connect'),
                      client: _client,
                      onConnected: () => setState(() => _showMonitor = true),
                    ),
            ),
    );
  }
}